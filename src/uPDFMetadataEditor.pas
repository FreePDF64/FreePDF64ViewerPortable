unit uPDFMetadataEditor;

interface

uses System.SysUtils, System.Classes, Vcl.Forms;

type
  TPDFMetadataValues = array[0..4] of string;

// Nur fuer die Dokumenteigenschaften: Deklarationen, keine ISO-Pruefung.
// False bedeutet, dass die Metadaten nicht vollstaendig gelesen werden konnten.
function ReadPDFStandardDeclarations(const SourceFile: string;
  out PDFADisplay, PDFXDisplay: string): Boolean;

function EditPDFMetadata(AOwner: TComponent; const SourceFile: string;
  const Initial: TPDFMetadataValues; const English: Boolean; const DesignIndex: Integer): Boolean;

implementation

uses System.IOUtils, System.RegularExpressions, Vcl.StdCtrls, Vcl.Controls,
  Vcl.Dialogs, Vcl.Graphics, Winapi.Windows, System.JSON, System.NetEncoding,
  System.Variants, System.Win.ComObj, Winapi.ActiveX;

// Verwendet die mitgelieferte PDFium-Bibliothek.
function MetaFPDF_LoadDocument(FileName, Password: PAnsiChar): Pointer; stdcall;
  external 'pdfium.dll' name 'FPDF_LoadDocument';
procedure MetaFPDF_CloseDocument(Doc: Pointer); stdcall;
  external 'pdfium.dll' name 'FPDF_CloseDocument';
function MetaFPDF_GetPageCount(Doc: Pointer): Integer; stdcall;
  external 'pdfium.dll' name 'FPDF_GetPageCount';
function MetaFPDF_GetMetaText(Doc: Pointer; Tag: PAnsiChar; Buffer: Pointer;
  BufLen: Cardinal): Cardinal; stdcall;
  external 'pdfium.dll' name 'FPDF_GetMetaText';
function MetaFPDF_GetSecurityHandlerRevision(Doc: Pointer): Integer; stdcall;
  external 'pdfium.dll' name 'FPDF_GetSecurityHandlerRevision';
function MetaFPDF_GetSignatureCount(Doc: Pointer): Integer; stdcall;
  external 'pdfium.dll' name 'FPDF_GetSignatureCount';
function MetaFPDFDoc_GetAttachmentCount(Doc: Pointer): Integer; stdcall;
  external 'pdfium.dll' name 'FPDFDoc_GetAttachmentCount';

function ReadPDFiumMeta(Doc: Pointer; const Key: AnsiString): string;
var
  N: Cardinal;
  Buffer: TArray<WideChar>;
begin
  Result := '';
  N := MetaFPDF_GetMetaText(Doc, PAnsiChar(Key), nil, 0);
  if N = 0 then Exit;
  if (N < 2) or (N > 1024*1024) or (N mod 2 <> 0) then
    raise Exception.Create('Invalid PDFium metadata length.');
  SetLength(Buffer, (N div 2) + 1);
  FillChar(Buffer[0], Length(Buffer)*SizeOf(WideChar), 0);
  if MetaFPDF_GetMetaText(Doc, PAnsiChar(Key), @Buffer[0], N) <> N then
    raise Exception.Create('PDFium metadata read failed.');
  Result := string(PWideChar(@Buffer[0]));
end;

procedure VerifyMetadataWithPDFium(const OriginalFile, TempFile: string;
  const Expected: TPDFMetadataValues);
const
  Keys: array[0..4] of AnsiString = ('Title','Author','Subject','Keywords','Creator');
var
  OriginalDoc, NewDoc: Pointer;
  OriginalName, TempName: UTF8String;
  I: Integer;
begin
  OriginalName := UTF8String(OriginalFile);
  TempName := UTF8String(TempFile);
  OriginalDoc := MetaFPDF_LoadDocument(PAnsiChar(OriginalName), nil);
  if OriginalDoc = nil then
    raise Exception.Create('PDFium cannot reopen the original PDF.');
  try
    NewDoc := MetaFPDF_LoadDocument(PAnsiChar(TempName), nil);
    if NewDoc = nil then
      raise Exception.Create('PDFium cannot open the newly written PDF.');
    try
      if MetaFPDF_GetPageCount(OriginalDoc) <> MetaFPDF_GetPageCount(NewDoc) then
        raise Exception.Create('PDFium page count differs after metadata update.');
      if MetaFPDFDoc_GetAttachmentCount(OriginalDoc) <> MetaFPDFDoc_GetAttachmentCount(NewDoc) then
        raise Exception.Create('PDFium attachment count differs after metadata update.');
      for I := 0 to 4 do
        if ReadPDFiumMeta(NewDoc, Keys[I]) <> Expected[I] then
          raise Exception.Create('PDFium metadata verification failed: ' + string(Keys[I]));
    finally
      MetaFPDF_CloseDocument(NewDoc);
    end;
  finally
    MetaFPDF_CloseDocument(OriginalDoc);
  end;
end;

const
  RDFNS = 'http://www.w3.org/1999/02/22-rdf-syntax-ns#';
  DCNS = 'http://purl.org/dc/elements/1.1/';
  PDFNS = 'http://ns.adobe.com/pdf/1.3/';
  XMPNS = 'http://ns.adobe.com/xap/1.0/';

function HasXMLNode(const Node: OleVariant): Boolean;
begin
  Result := not VarIsEmpty(Node) and not VarIsNull(Node);
  if Result and (VarType(Node) = varDispatch) then
    Result := TVarData(Node).VDispatch <> nil;
end;

// Namespace-bewusste XML-Verarbeitung, auch bei mehreren rdf:Description,
// abweichenden Präfixen, Attributen, leeren Elementen und Sprachalternativen.
function UpdateXMP(const XMLFile: string; const Values: TPDFMetadataValues): TBytes;
var
  Doc, Descriptions, FirstDesc: OleVariant;
  XML: string;
  HR: HResult;
  procedure SetField(const Tag, NS, Value, ContainerTag: string);
  var
    Desc, Attr, Node, Container, Item, NewAttr, Child: OleVariant;
    I: Integer;
    Found: Boolean;
    procedure UpdateNode;
    begin
      if ContainerTag = '' then
      begin
        Child := Node.selectSingleNode('rdf:value');
        if HasXMLNode(Child) then Child.text := Value
        else
        begin
          Child := Node.selectSingleNode('*|@rdf:resource');
          if HasXMLNode(Child) then
            raise Exception.Create('Unsupported structured XMP property: ' + Tag);
          Node.text := Value;
        end;
        Exit;
      end;
      Container := Node.selectSingleNode('rdf:Alt|rdf:Seq|rdf:Bag');
      if not HasXMLNode(Container) then
      begin
        Child := Node.selectSingleNode('*|@rdf:resource');
        if HasXMLNode(Child) then
          raise Exception.Create('Unsupported structured XMP property: ' + Tag);
        Node.text := '';
        Container := Doc.createNode(1, ContainerTag, RDFNS);
        Node.appendChild(Container);
      end;
      if string(Container.baseName) = 'Alt' then
        Item := Container.selectSingleNode('rdf:li[@xml:lang="x-default"]')
      else
        Item := Container.selectSingleNode('rdf:li[1]');
      if not HasXMLNode(Item) then
      begin
        Item := Doc.createNode(1, 'rdf:li', RDFNS);
        if string(Container.baseName) = 'Alt' then
        begin
          NewAttr := Doc.createNode(2, 'xml:lang', 'http://www.w3.org/XML/1998/namespace');
          NewAttr.nodeValue := 'x-default';
          Item.attributes.setNamedItem(NewAttr);
          Child := Container.selectSingleNode('rdf:li[1]');
          if HasXMLNode(Child) then Container.insertBefore(Item, Child)
          else Container.appendChild(Item);
        end
        else Container.appendChild(Item);
      end;
      Child := Item.selectSingleNode('rdf:value');
      if HasXMLNode(Child) then Child.text := Value
      else
      begin
        Child := Item.selectSingleNode('*|@rdf:resource');
        if HasXMLNode(Child) then
          raise Exception.Create('Unsupported structured XMP list item: ' + Tag);
        Item.text := Value;
      end;
    end;
  begin
    Found := False;
    for I := 0 to Integer(Descriptions.length) - 1 do
    begin
      Desc := Descriptions.item(I);
      Attr := Desc.selectSingleNode('@' + Tag);
      Node := Desc.selectSingleNode(Tag);
      if HasXMLNode(Attr) then
      begin
        Found := True;
        if ContainerTag = '' then Attr.nodeValue := Value
        else
        begin
          Desc.removeAttributeNode(Attr);
          if not HasXMLNode(Node) then
          begin
            Node := Doc.createNode(1, Tag, NS);
            Desc.appendChild(Node);
          end;
        end;
      end;
      if HasXMLNode(Node) then
      begin
        Found := True;
        UpdateNode;
      end;
    end;
    if not Found and (Value <> '') then
    begin
      Node := Doc.createNode(1, Tag, NS);
      FirstDesc.appendChild(Node);
      UpdateNode;
    end;
  end;
begin
  HR := OleInitialize(nil);
  if HR < 0 then raise Exception.Create('XMP XML initialization failed.');
  try
    Doc := CreateOleObject('Msxml2.DOMDocument.6.0');
    Doc.async := False;
    Doc.validateOnParse := False;
    Doc.resolveExternals := False;
    Doc.preserveWhiteSpace := True;
    Doc.setProperty('ProhibitDTD', True);
    Doc.setProperty('SelectionLanguage', 'XPath');
    Doc.setProperty('SelectionNamespaces',
      'xmlns:rdf="' + RDFNS + '" xmlns:dc="' + DCNS +
      '" xmlns:pdf="' + PDFNS + '" xmlns:xmp="' + XMPNS + '"');
    if not Boolean(Doc.load(XMLFile)) then
      raise Exception.Create('Invalid XMP XML packet.');
    Descriptions := Doc.selectNodes('//rdf:RDF/rdf:Description[not(@rdf:about) or @rdf:about=""]');
    if Integer(Descriptions.length) = 0 then
      raise Exception.Create('Unsupported XMP document subject.');
    FirstDesc := Descriptions.item(0);
    SetField('dc:title', DCNS, Values[0], 'rdf:Alt');
    SetField('dc:creator', DCNS, Values[1], 'rdf:Seq');
    SetField('dc:description', DCNS, Values[2], 'rdf:Alt');
    SetField('pdf:Keywords', PDFNS, Values[3], '');
    SetField('xmp:CreatorTool', XMPNS, Values[4], '');
    XML := string(Doc.xml);
    // Die Ausgabe wird UTF-8. Eine alte XML-Kodierungsdeklaration darf nicht bleiben.
    XML := TRegEx.Replace(XML, '^\s*<\?xml\s+.*?\?>', '', [roSingleLine]);
    Result := TEncoding.UTF8.GetBytes(XML);
  finally
    FirstDesc := Unassigned;
    Descriptions := Unassigned;
    Doc := Unassigned;
    OleUninitialize;
  end;
end;

// QPDF gehört bereits zum Viewer (AES-Verschlüsselung). Selektive JSON-v2-
// Abfragen lesen ausschließlich Trailer, Katalog, Info und XMP-Stream.
// QPDF löst indirekte Längen, Objektstreams, XRef-Streams und Filter auf.
// QPDF-Aufruf ohne Shell und ohne stdin-Argumentdatei. Anders als bei der
// Verschlüsselung werden hier keine Passwörter übergeben.
procedure RunMetadataQPDF(const Exe, Args, LogFile, Step: string;
  TimeoutMS: DWORD = INFINITE);
const
  MaxDiagnosticBytes = 8192;
var
  SA: TSecurityAttributes;
  SI: TStartupInfo;
  PI: TProcessInformation;
  InputHandle, LogHandle: THandle;
  Cmd, Arg, Diagnostic, CurrentDir: string;
  Lines: TStringList;
  Code, WaitResult: DWORD;
  FS: TFileStream;
  Bytes: TBytes;
begin
  Cmd := '"' + Exe + '"';
  Lines := TStringList.Create;
  try
    Lines.Text := Args;
    for Arg in Lines do
    begin
      if Arg = '' then Continue;
      // Dateipfade unter Windows können keine Anführungszeichen enthalten.
      // Alle hier übergebenen Pfade sind Dateinamen, keine Verzeichnisse.
      if Pos('"', Arg) > 0 then raise Exception.Create('Invalid QPDF argument.');
      Cmd := Cmd + ' "' + Arg + '"';
    end;
  finally Lines.Free; end;
  CurrentDir := ExtractFilePath(Exe);
  UniqueString(Cmd);
  ZeroMemory(@SA, SizeOf(SA)); SA.nLength := SizeOf(SA); SA.bInheritHandle := True;
  InputHandle := CreateFile('NUL', GENERIC_READ, FILE_SHARE_READ or FILE_SHARE_WRITE,
    @SA, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, 0);
  if InputHandle = INVALID_HANDLE_VALUE then RaiseLastOSError;
  try
    LogHandle := CreateFile(PChar(LogFile), GENERIC_WRITE, FILE_SHARE_READ,
      @SA, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, 0);
    if LogHandle = INVALID_HANDLE_VALUE then RaiseLastOSError;
    try
      ZeroMemory(@SI, SizeOf(SI)); SI.cb := SizeOf(SI);
      SI.dwFlags := STARTF_USESTDHANDLES;
      SI.hStdInput := InputHandle; SI.hStdOutput := LogHandle; SI.hStdError := LogHandle;
      if not CreateProcess(PChar(Exe), PChar(Cmd), nil, nil, True,
        CREATE_NO_WINDOW, nil, PChar(CurrentDir), SI, PI) then RaiseLastOSError;
      try
        WaitResult := WaitForSingleObject(PI.hProcess, TimeoutMS);
        if WaitResult = WAIT_TIMEOUT then
        begin
          if TerminateProcess(PI.hProcess, 1) then
            WaitForSingleObject(PI.hProcess, 1000);
          raise Exception.Create('QPDF metadata query timed out.');
        end;
        if WaitResult <> WAIT_OBJECT_0 then RaiseLastOSError;
        if not GetExitCodeProcess(PI.hProcess, Code) then RaiseLastOSError;
      finally
        CloseHandle(PI.hThread); CloseHandle(PI.hProcess);
      end;
    finally CloseHandle(LogHandle); end;
  finally CloseHandle(InputHandle); end;

  if Code <> 0 then
  begin
    Diagnostic := '';
    FS := TFileStream.Create(LogFile, fmOpenRead or fmShareDenyWrite);
    try
      // Begrenzte Fehlerausgabe (auch bei sehr großen oder beschädigten PDFs).
      if FS.Size > MaxDiagnosticBytes then FS.Position := FS.Size - MaxDiagnosticBytes;
      SetLength(Bytes, Integer(FS.Size - FS.Position));
      if Length(Bytes) <> 0 then
      begin
        FS.ReadBuffer(Bytes[0], Length(Bytes));
        Diagnostic := Trim(TEncoding.UTF8.GetString(Bytes));
      end;
    finally FS.Free; end;
    if Length(Diagnostic) > 1800 then
      Diagnostic := Copy(Diagnostic, Length(Diagnostic)-1799, 1800);
    raise Exception.Create('QPDF metadata command failed: ' + Step + ' (' + IntToStr(Code) +
      ')' + sLineBreak + Diagnostic);
  end;
end;

function RequireJSONObject(Value: TJSONValue): TJSONObject;
begin
  if not (Value is TJSONObject) then
    raise Exception.Create('Invalid QPDF metadata JSON structure.');
  Result := TJSONObject(Value);
end;

function JSONObjectMember(Obj: TJSONObject; const Key: string): TJSONObject;
begin
  Result := RequireJSONObject(Obj.GetValue(Key));
end;

function JSONText(Obj: TJSONObject; const Key: string): string;
var V: TJSONValue;
begin
  V := Obj.GetValue(Key);
  if not (V is TJSONString) then
    raise Exception.Create('Invalid QPDF metadata JSON value: ' + Key);
  Result := V.Value;
end;

function JSONReference(Obj: TJSONObject; const Key: string; Optional: Boolean): string;
var V: TJSONValue;
begin
  V := Obj.GetValue(Key);
  if Optional and ((V = nil) or (V is TJSONNull)) then Exit('');
  Result := JSONText(Obj, Key);
  if not TRegEx.IsMatch(Result, '^\d+ \d+ R$') then
    raise Exception.Create('Invalid QPDF metadata object reference: ' + Key);
end;

function ObjectOption(const Ref: string): string;
begin
  Result := '--json-object=' + StringReplace(Copy(Ref, 1, Length(Ref)-2), ' ', ',', [rfReplaceAll]);
end;

procedure SetJSONText(Obj: TJSONObject; const Key, Value: string);
begin
  Obj.RemovePair(Key).Free;
  Obj.AddPair(Key, Value);
end;

function ReadMetadataJSON(const FileName: string): TJSONObject;
var FS: TFileStream; Bytes: TBytes; V: TJSONValue;
begin
  FS := TFileStream.Create(FileName, fmOpenRead or fmShareDenyWrite);
  try
    if (FS.Size <= 0) or (FS.Size > 32*1024*1024) then
      raise Exception.Create('Invalid or oversized QPDF metadata JSON.');
    SetLength(Bytes, Integer(FS.Size));
    FS.ReadBuffer(Bytes[0], Length(Bytes));
  finally FS.Free; end;
  V := TJSONObject.ParseJSONValue(TEncoding.UTF8.GetString(Bytes));
  if not (V is TJSONObject) then
  begin
    V.Free;
    raise Exception.Create('Invalid QPDF metadata JSON.');
  end;
  Result := TJSONObject(V);
end;

function JSONObjects(Root: TJSONObject; Index: Integer): TJSONObject;
var V: TJSONValue; A: TJSONArray;
begin
  V := Root.GetValue('qpdf');
  if not (V is TJSONArray) then raise Exception.Create('Invalid QPDF metadata JSON.');
  A := TJSONArray(V);
  if A.Count <> 2 then raise Exception.Create('Invalid QPDF metadata JSON.');
  Result := RequireJSONObject(A.Items[Index]);
end;

// XMP-Eigenschaften werden nach Namespace-URI statt nach Praefix gelesen.
// MSXML verarbeitet die Originalbytes (auch UTF-16); DTDs und externe
// Ressourcen bleiben wie beim vorhandenen Metadateneditor deaktiviert.
procedure ReadStandardXMP(const XMLFile: string; out PDFADisplay, PDFXDisplay: string);
const
  PDFANS = 'http://www.aiim.org/pdfa/ns/id/';
  PDFXNS = 'http://www.npes.org/pdfx/ns/id/';
  LegacyPDFXNS = 'http://ns.adobe.com/pdfx/1.3/';
var
  Doc, Node: OleVariant;
  Part, Grade, XVersion, XGrade: string;
  HR: HResult;
  function Field(const QName: string): string;
  const
    Desc = '//rdf:RDF/rdf:Description[not(@rdf:about) or @rdf:about=""]';
  begin
    Result := '';
    Node := Doc.selectSingleNode(Desc + '/@' + QName + ' | ' + Desc + '/' + QName);
    if HasXMLNode(Node) then Result := Trim(string(Node.text));
    Node := Unassigned;
  end;
begin
  PDFADisplay := '';
  PDFXDisplay := '';
  HR := OleInitialize(nil);
  if HR < 0 then raise Exception.Create('XMP XML initialization failed.');
  try
    Doc := CreateOleObject('Msxml2.DOMDocument.6.0');
    Doc.async := False;
    Doc.validateOnParse := False;
    Doc.resolveExternals := False;
    Doc.setProperty('ProhibitDTD', True);
    Doc.setProperty('SelectionLanguage', 'XPath');
    Doc.setProperty('SelectionNamespaces',
      'xmlns:rdf="' + RDFNS + '" xmlns:aid="' + PDFANS +
      '" xmlns:xid="' + PDFXNS + '" xmlns:legacyx="' + LegacyPDFXNS + '"');
    if not Boolean(Doc.load(XMLFile)) then
      raise Exception.Create('Invalid XMP XML packet.');
    Part := Field('aid:part');
    Grade := LowerCase(Field('aid:conformance'));
    if TRegEx.IsMatch(Part, '^[1-9][0-9]{0,2}$') then
    begin
      PDFADisplay := 'PDF/A-' + Part;
      if TRegEx.IsMatch(Grade, '^[a-z]$') then
        PDFADisplay := PDFADisplay + Grade;
    end;
    XVersion := Field('xid:GTS_PDFXVersion');
    if XVersion = '' then XVersion := Field('legacyx:GTS_PDFXVersion');
    XGrade := Field('xid:GTS_PDFXConformance');
    if XGrade = '' then XGrade := Field('legacyx:GTS_PDFXConformance');
    if SameText(XVersion, 'PDF/X-1:2001') and
       SameText(XGrade, 'PDF/X-1a:2001') then XVersion := XGrade;
    if TRegEx.IsMatch(XVersion, '^PDF/X-[0-9]+[A-Za-z0-9]*(?::[0-9]{4})?$', [roIgnoreCase]) then
      PDFXDisplay := XVersion;
  finally
    Node := Unassigned;
    Doc := Unassigned;
    OleUninitialize;
  end;
end;

function ReadPDFStandardDeclarations(const SourceFile: string;
  out PDFADisplay, PDFXDisplay: string): Boolean;
const
  QueryTimeoutMS = 3000;
var
  Exe, WorkDir, JSONFile, XMLFile, LogFile, RootRef, InfoRef, MetaRef, Options: string;
  XMPA, XMPX, InfoA, InfoX, InfoGrade: string;
  Root: TJSONObject;
  Trailer, Catalog, Info, Stream, Dict: TJSONObject;
  V: TJSONValue;
  XMPBytes: TBytes;
  procedure Query(const Args: string);
  begin
    FreeAndNil(Root);
    if FileExists(JSONFile) and not System.SysUtils.DeleteFile(JSONFile) then RaiseLastOSError;
    RunMetadataQPDF(Exe, '--json-output=2' + #10 + Args + #10 +
      ExpandFileName(SourceFile) + #10 + JSONFile, LogFile, 'PDF standard declarations',
      QueryTimeoutMS);
    Root := ReadMetadataJSON(JSONFile);
  end;
  function InfoString(const Key: string): string;
  var Item: TJSONValue;
      Raw: string;
  begin
    Result := '';
    Item := Info.GetValue(Key);
    if not (Item is TJSONString) then Exit;
    Raw := Item.Value;
    // QPDF JSON-v2 kennzeichnet Unicode-PDF-Strings durch u:.
    // Eine PDF-Normkennung muss als Text lesbar sein.
    if Copy(Raw, 1, 2) = 'u:' then Result := Trim(Copy(Raw, 3, MaxInt));
  end;
begin
  Result := False;
  PDFADisplay := '';
  PDFXDisplay := '';
  Exe := IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0))) + 'qpdf\qpdf.exe';
  if not FileExists(Exe) or not FileExists(SourceFile) then Exit;
  Root := nil;
  try
    WorkDir := TPath.Combine(TPath.GetTempPath, 'FreePDF64_Standards_' + TGUID.NewGuid.ToString);
    if not CreateDir(WorkDir) then Exit;
    JSONFile := TPath.Combine(WorkDir, 'objects.json');
    XMLFile := TPath.Combine(WorkDir, 'packet.xml');
    LogFile := TPath.Combine(WorkDir, 'qpdf.log');
    try
      // Nur Trailer, Katalog, Info und XMP lesen. Kein Seiten- oder Bildscan.
      Query('--json-object=trailer' + #10 + '--json-stream-data=none');
      Trailer := JSONObjectMember(JSONObjectMember(JSONObjects(Root, 1), 'trailer'), 'value');
      RootRef := JSONReference(Trailer, '/Root', False);
      InfoRef := JSONReference(Trailer, '/Info', True);
      Options := ObjectOption(RootRef);
      if InfoRef <> '' then Options := Options + #10 + ObjectOption(InfoRef);
      Query(Options + #10 + '--json-stream-data=none');
      Catalog := JSONObjectMember(JSONObjectMember(JSONObjects(Root, 1), 'obj:' + RootRef), 'value');
      MetaRef := JSONReference(Catalog, '/Metadata', True);
      if InfoRef <> '' then
      begin
        Info := JSONObjectMember(JSONObjectMember(JSONObjects(Root, 1), 'obj:' + InfoRef), 'value');
        InfoA := InfoString('/GTS_PDFA1Version');
        if TRegEx.IsMatch(InfoA, '^PDF/A-1[ab](?::2005)?$', [roIgnoreCase]) then
          PDFADisplay := InfoA;
        InfoX := InfoString('/GTS_PDFXVersion');
        InfoGrade := InfoString('/GTS_PDFXConformance');
        if SameText(InfoX, 'PDF/X-1:2001') and SameText(InfoGrade, 'PDF/X-1a:2001') then
          InfoX := InfoGrade;
        if InfoX = '' then InfoX := InfoString('/PDFXVersion');
        if TRegEx.IsMatch(InfoX, '^PDF/X-[0-9]+[A-Za-z0-9]*(?::[0-9]{4})?$', [roIgnoreCase]) then
          PDFXDisplay := InfoX;
      end;
      if MetaRef <> '' then
      begin
        Query(ObjectOption(MetaRef) + #10 + '--json-stream-data=inline' + #10 +
          '--decode-level=generalized');
        Stream := JSONObjectMember(JSONObjectMember(JSONObjects(Root, 1), 'obj:' + MetaRef), 'stream');
        Dict := JSONObjectMember(Stream, 'dict');
        V := Dict.GetValue('/Filter');
        if (V <> nil) and not (V is TJSONNull) then Exit;
        XMPBytes := TNetEncoding.Base64.DecodeStringToBytes(JSONText(Stream, 'data'));
        if (Length(XMPBytes) = 0) or (Length(XMPBytes) > 8*1024*1024) then Exit;
        TFile.WriteAllBytes(XMLFile, XMPBytes);
        ReadStandardXMP(XMLFile, XMPA, XMPX);
        // XMP ist die aktuelle Identifikationsquelle; Info bleibt Legacy-Fallback.
        if XMPA <> '' then PDFADisplay := XMPA;
        if XMPX <> '' then
        begin
          if not (SameText(XMPX, 'PDF/X-1:2001') and
                  SameText(PDFXDisplay, 'PDF/X-1a:2001')) then PDFXDisplay := XMPX;
        end;
      end;
      Result := True;
    finally
      Root.Free;
      System.SysUtils.DeleteFile(JSONFile);
      System.SysUtils.DeleteFile(XMLFile);
      System.SysUtils.DeleteFile(LogFile);
      RemoveDir(WorkDir);
    end;
  except
    // Fehlende/gesperrte/defekte Metadaten duerfen den Inspektor nicht blockieren.
    Result := False;
  end;
end;

procedure CheckSourcePDF(const FileName: string);
var Doc: Pointer; Name: UTF8String;
begin
  Name := UTF8String(FileName);
  Doc := MetaFPDF_LoadDocument(PAnsiChar(Name), nil);
  if Doc = nil then raise Exception.Create('PDFium cannot open the original PDF.');
  try
    if MetaFPDF_GetSecurityHandlerRevision(Doc) >= 0 then
      raise Exception.Create('Encrypted PDFs are not supported.');
    if MetaFPDF_GetSignatureCount(Doc) <> 0 then
      raise Exception.Create('Digitally signed PDFs are not supported.');
  finally MetaFPDF_CloseDocument(Doc); end;
end;

procedure AppendMetadata(const SourceFile, DestFile: string; const Values: TPDFMetadataValues);
const
  Keys: array[0..4] of string = ('/Title','/Author','/Subject','/Keywords','/Creator');
var
  Src: TFileStream;
  Exe, WorkDir, JSONFile, UpdateFile, XMLFile, TempFile, LogFile: string;
  RootRef, InfoRef, MetaRef, Options: string;
  TrailerJSON, ObjectsJSON, XMPJSON, UpdateJSON: TJSONObject;
  Trailer, Info, Catalog, Header, UpdatedObjects, InfoObject, MetaObject, Stream, Dict: TJSONObject;
  Arr: TJSONArray;
  XMPBytes: TBytes;
  I, MaxObject: Integer;
  V: TJSONValue;
  OldCursor: TCursor;
  procedure Query(const Args, Step: string);
  begin
    if FileExists(JSONFile) and not System.SysUtils.DeleteFile(JSONFile) then RaiseLastOSError;
    RunMetadataQPDF(Exe, '--json-output=2' + #10 + Args + #10 +
      ExpandFileName(SourceFile) + #10 + JSONFile, LogFile, Step);
  end;
begin
  if SameText(ExpandFileName(SourceFile), ExpandFileName(DestFile)) then
    raise Exception.Create('Choose a different destination file.');
  Exe := IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0))) + 'qpdf\qpdf.exe';
  if not FileExists(Exe) then raise Exception.Create('QPDF missing.');
  Src := TFileStream.Create(SourceFile, fmOpenRead or fmShareDenyWrite);
  try
    CheckSourcePDF(SourceFile);
    WorkDir := TPath.Combine(ExtractFilePath(ExpandFileName(DestFile)),
      '.FreePDF64_Metadata_' + TGUID.NewGuid.ToString);
    if not CreateDir(WorkDir) then RaiseLastOSError;
    JSONFile := TPath.Combine(WorkDir, 'objects.json');
    UpdateFile := TPath.Combine(WorkDir, 'update.json');
    XMLFile := TPath.Combine(WorkDir, 'packet.xml');
    TempFile := TPath.Combine(WorkDir, 'result.pdf');
    LogFile := TPath.Combine(WorkDir, 'qpdf.log');
    TrailerJSON := nil; ObjectsJSON := nil; XMPJSON := nil; UpdateJSON := nil;
    OldCursor := Screen.Cursor; Screen.Cursor := crHourGlass;
    try
      Query('--json-object=trailer' + #10 + '--json-stream-data=none', 'JSON Trailer');
      TrailerJSON := ReadMetadataJSON(JSONFile);
      Trailer := JSONObjectMember(JSONObjectMember(JSONObjects(TrailerJSON, 1), 'trailer'), 'value');
      V := Trailer.GetValue('/Encrypt');
      if (V <> nil) and not (V is TJSONNull) then raise Exception.Create('Encrypted PDFs are not supported.');
      RootRef := JSONReference(Trailer, '/Root', False);
      InfoRef := JSONReference(Trailer, '/Info', True);
      Options := ObjectOption(RootRef);
      if InfoRef <> '' then Options := Options + #10 + ObjectOption(InfoRef);
      Query(Options + #10 + '--json-stream-data=none', 'JSON Catalog/Info');
      ObjectsJSON := ReadMetadataJSON(JSONFile);
      Catalog := JSONObjectMember(JSONObjectMember(JSONObjects(ObjectsJSON, 1), 'obj:' + RootRef), 'value');
      MetaRef := JSONReference(Catalog, '/Metadata', True);

      UpdateJSON := TJSONObject.Create;
      Arr := TJSONArray.Create; UpdateJSON.AddPair('qpdf', Arr);
      Header := TJSONObject.Create; Arr.AddElement(Header);
      Header.AddPair('jsonversion', TJSONNumber.Create(2));
      UpdatedObjects := TJSONObject.Create; Arr.AddElement(UpdatedObjects);

      if InfoRef <> '' then
      begin
        Info := JSONObjectMember(JSONObjectMember(JSONObjects(ObjectsJSON, 1), 'obj:' + InfoRef), 'value');
        Info := TJSONObject(Info.Clone);
      end
      else
      begin
        V := JSONObjects(TrailerJSON, 0).GetValue('maxobjectid');
        if (V = nil) or not TryStrToInt(V.Value, MaxObject) or
          (MaxObject < 1) or (MaxObject >= MaxInt-1) then
          raise Exception.Create('Invalid QPDF metadata object count.');
        InfoRef := IntToStr(MaxObject+1) + ' 0 R';
        Trailer := TJSONObject(Trailer.Clone);
        InfoObject := TJSONObject.Create;
        UpdatedObjects.AddPair('trailer', InfoObject);
        InfoObject.AddPair('value', Trailer);
        SetJSONText(Trailer, '/Info', InfoRef);
        // Veraltete Felder eines XRef-Streams gehören nicht zum logischen Trailer.
        for I := 0 to 6 do
          case I of
            0: Trailer.RemovePair('/Type').Free;
            1: Trailer.RemovePair('/Length').Free;
            2: Trailer.RemovePair('/Filter').Free;
            3: Trailer.RemovePair('/DecodeParms').Free;
            4: Trailer.RemovePair('/W').Free;
            5: Trailer.RemovePair('/Index').Free;
            6: Trailer.RemovePair('/Prev').Free;
          end;
        Trailer.RemovePair('/XRefStm').Free;
        // /Size muss vorhanden bleiben; QPDF passt die Größe beim Schreiben an.
        Info := TJSONObject.Create;
      end;
      InfoObject := TJSONObject.Create;
      UpdatedObjects.AddPair('obj:' + InfoRef, InfoObject);
      InfoObject.AddPair('value', Info);
      for I := 0 to 4 do SetJSONText(Info, Keys[I], 'u:' + Values[I]);

      if MetaRef <> '' then
      begin
        Query(ObjectOption(MetaRef) + #10 + '--json-stream-data=inline' + #10 + '--decode-level=generalized', 'JSON XMP');
        XMPJSON := ReadMetadataJSON(JSONFile);
        Stream := JSONObjectMember(JSONObjectMember(JSONObjects(XMPJSON, 1), 'obj:' + MetaRef), 'stream');
        Dict := JSONObjectMember(Stream, 'dict');
        V := Dict.GetValue('/Filter');
        if (V <> nil) and not (V is TJSONNull) then
          raise Exception.Create('Unsupported XMP compression filter.');
        XMPBytes := TNetEncoding.Base64.DecodeStringToBytes(JSONText(Stream, 'data'));
        if (Length(XMPBytes) = 0) or (Length(XMPBytes) > 8*1024*1024) then
          raise Exception.Create('Invalid or oversized XMP packet.');
        TFile.WriteAllBytes(XMLFile, XMPBytes);
        try
          XMPBytes := UpdateXMP(XMLFile, Values);
        except
          on E: Exception do raise Exception.Create('XMP update failed: ' + E.Message);
        end;
        Stream := TJSONObject(Stream.Clone);
        MetaObject := TJSONObject.Create;
        UpdatedObjects.AddPair('obj:' + MetaRef, MetaObject);
        MetaObject.AddPair('stream', Stream);
        Dict := JSONObjectMember(Stream, 'dict');
        Dict.RemovePair('/Length').Free;
        Dict.RemovePair('/Filter').Free;
        Dict.RemovePair('/DecodeParms').Free;
        // QPDF erwartet bei 'data' ungefaltetes Base64. Statt erneut zu kodieren,
        // die bearbeitete UTF-8-XML-Datei unverändert als Streamdaten übergeben.
        TFile.WriteAllBytes(XMLFile, XMPBytes);
        Stream.RemovePair('data').Free;
        SetJSONText(Stream, 'datafile', XMLFile);
      end;
      TFile.WriteAllBytes(UpdateFile, TEncoding.UTF8.GetBytes(UpdateJSON.ToJSON));
      RunMetadataQPDF(Exe, ExpandFileName(SourceFile) + #10 + '--update-from-json=' + UpdateFile +
        #10 + TempFile, LogFile, '--update-from-json');
      RunMetadataQPDF(Exe, '--check' + #10 + TempFile, LogFile, '--check');
      VerifyMetadataWithPDFium(SourceFile, TempFile, Values);
      if FileExists(DestFile) then
      begin
        if not Winapi.Windows.ReplaceFile(PChar(DestFile), PChar(TempFile), nil, 0, nil, nil) then
          raise Exception.Create('Cannot replace the existing PDF. Close it in other applications and try again.');
      end
      else if not Winapi.Windows.MoveFile(PChar(TempFile), PChar(DestFile)) then
        raise Exception.Create('Cannot create the destination PDF.');
    finally
      Screen.Cursor := OldCursor;
      UpdateJSON.Free; XMPJSON.Free; ObjectsJSON.Free; TrailerJSON.Free;
      System.SysUtils.DeleteFile(JSONFile);
      System.SysUtils.DeleteFile(UpdateFile);
      System.SysUtils.DeleteFile(XMLFile);
      System.SysUtils.DeleteFile(TempFile);
      System.SysUtils.DeleteFile(LogFile);
      RemoveDir(WorkDir);
    end;
  finally Src.Free; end;
end;

// Interne Schreibdiagnosen in verständliche vollständige DE/EN-Meldungen umsetzen.
// QPDF-Rückgabecode und Originalmeldung bei einem Prozessfehler gezielt anzeigen.
function MetadataErrorText(const Detail: string; English: Boolean): string;
var D: string;
begin
  D := LowerCase(Detail);
  if Pos('qpdf metadata command failed:', D) = 1 then
  begin
    if English then Result := 'QPDF could not process or validate the PDF. The destination file was not changed.'
    else Result := 'QPDF konnte die PDF nicht verarbeiten oder prüfen. Die Zieldatei wurde nicht verändert.';
    Result := Result + sLineBreak + sLineBreak + 'QPDF: ' +
      Copy(Detail, Length('QPDF metadata command failed: ')+1, MaxInt);
  end
  else if Pos('cannot replace the existing pdf', D) > 0 then
  begin
    if English then Result := 'The existing PDF could not be replaced. Close it in other applications and try again.'
    else Result := 'Die vorhandene PDF-Datei konnte nicht ersetzt werden. Schließen Sie die Datei in anderen Anwendungen und versuchen Sie es erneut.';
  end
  else if (Pos('cannot create the destination pdf', D) > 0) or
          (Pos('access is denied', D) > 0) or (Pos('zugriff verweigert', D) > 0) then
  begin
    if English then Result := 'The destination PDF could not be created. Check folder permissions and whether the file is in use.'
    else Result := 'Die Ziel-PDF konnte nicht erstellt werden. Prüfen Sie die Ordnerberechtigungen und ob die Datei verwendet wird.';
  end
  else if Pos('digitally signed', D) > 0 then
  begin
    if English then Result := 'This PDF contains a digital signature. Editing its metadata is blocked to protect the signature.'
    else Result := 'Diese PDF enthält eine digitale Signatur. Die Metadatenbearbeitung wurde zum Schutz der Signatur verhindert.';
  end
  else if Pos('encrypted pdf', D) > 0 then
  begin
    if English then Result := 'Encrypted PDF files cannot currently be edited.'
    else Result := 'Verschlüsselte PDF-Dateien können derzeit nicht bearbeitet werden.';
  end
  else if Pos('qpdf missing', D) > 0 then
  begin
    if English then Result := 'qpdf\qpdf.exe is missing. It is required to save PDF metadata.'
    else Result := 'qpdf\qpdf.exe fehlt. Es wird zum Speichern der PDF-Metadaten benötigt.';
  end
  else if (Pos('xmp', D) > 0) or (Pos('rdf/xml', D) > 0) then
  begin
    if English then Result := 'The XMP metadata structure in this PDF is not supported.'
    else Result := 'Die XMP-Metadatenstruktur dieser PDF wird noch nicht unterstützt.';
  end
  else if (Pos('pdfium', D) > 0) or (Pos('verification', D) > 0) or
          (Pos('page count differs', D) > 0) then
  begin
    if English then Result := 'The generated PDF failed validation. The destination file was not changed.'
    else Result := 'Die erzeugte PDF hat die Prüfung nicht bestanden. Die Zieldatei wurde nicht verändert.';
  end
  else if (Pos('unsupported', D) > 0) or (Pos('invalid', D) > 0) or
          (Pos('incomplete', D) > 0) then
  begin
    if English then Result := 'The PDF structure is invalid or not yet supported.'
    else Result := 'Die PDF-Struktur ist ungültig oder wird noch nicht unterstützt.';
  end
  else
  begin
    if English then Result := 'The PDF metadata could not be saved. Check the file and access permissions.'
    else Result := 'Die PDF-Metadaten konnten nicht gespeichert werden. Prüfen Sie die Datei und die Zugriffsberechtigungen.';
  end;
end;

function EditPDFMetadata(AOwner: TComponent; const SourceFile: string;
  const Initial: TPDFMetadataValues; const English: Boolean; const DesignIndex: Integer): Boolean;
const DE: array[0..4] of string = ('Titel','Autor','Betreff','Schlüsselwörter','Ersteller');
      EN: array[0..4] of string = ('Title','Author','Subject','Keywords','Creator');
var F: TForm; Ed: array[0..4] of TEdit; L: TLabel; B: TButton;
    D: TSaveDialog; V: TPDFMetadataValues; I, PPI: Integer;
    function Px(N: Integer): Integer;
    begin Result := Round(Int64(N) * PPI / 96); end;
begin
  Result := False;
  F := TForm.CreateNew(AOwner);
  try
    if English then F.Caption := 'Edit PDF metadata' else F.Caption := 'PDF-Metadaten bearbeiten';
    F.Scaled := False;
    F.Font.Name := 'Segoe UI'; F.Font.Size := 9;
    case DesignIndex of
      1: begin F.Color := RGB(249,251,254); F.Font.Color := RGB(35,48,65); end;
      3: begin F.Color := RGB(232,232,232); F.Font.Color := clBlack; end;
      5: begin F.Color := RGB(220,233,247); F.Font.Color := RGB(24,55,88); end;
      6: begin F.Color := RGB(231,234,237); F.Font.Color := RGB(49,57,65); end;
    else begin F.Color := clBtnFace; F.Font.Color := clWindowText; end;
    end;
    PPI := 96;
    if AOwner is TControl then
      if GetParentForm(TControl(AOwner)) <> nil then
        PPI := GetParentForm(TControl(AOwner)).CurrentPPI;
    if PPI < 96 then PPI := 96;
    F.BorderStyle := bsDialog; F.Position := poDesigned;
    F.ClientWidth := Px(480); F.ClientHeight := Px(250);
    // Dialog am Viewer-Hauptfenster statt am gesamten Bildschirm ausrichten.
    // AOwner ist die PDF-Ansicht; ihr ParentForm ist das Viewer-Fenster.
    if (AOwner is TControl) and (GetParentForm(TControl(AOwner)) <> nil) then
    begin
      F.PopupMode := pmExplicit;
      F.PopupParent := GetParentForm(TControl(AOwner));
      F.Left := F.PopupParent.Left + (F.PopupParent.Width - F.Width) div 2;
      F.Top := F.PopupParent.Top + (F.PopupParent.Height - F.Height) div 2;
    end
    else
      F.Position := poScreenCenter;
    for I := 0 to 4 do
    begin
      L := TLabel.Create(F); L.Parent := F;
      if English then L.Caption := EN[I] else L.Caption := DE[I];
      L.SetBounds(Px(14), Px(17+I*35), Px(125), Px(24));
      Ed[I] := TEdit.Create(F); Ed[I].Parent := F;
      Ed[I].Text := Initial[I]; Ed[I].SetBounds(Px(145), Px(13+I*35), Px(320), Px(27));
      Ed[I].Color := clWindow; Ed[I].Font.Color := clWindowText;
    end;
    B := TButton.Create(F); B.Parent := F; B.ModalResult := mrOk;
    if English then B.Caption := 'Save as...' else B.Caption := 'Speichern unter...';
    B.SetBounds(Px(230), Px(202), Px(130), Px(32)); B.Default := True;
    B := TButton.Create(F); B.Parent := F; B.ModalResult := mrCancel;
    if English then B.Caption := 'Cancel' else B.Caption := 'Abbrechen';
    B.SetBounds(Px(370), Px(202), Px(95), Px(32)); B.Cancel := True;
    // Den Metadateneditor geöffnet lassen, wenn die Dateiauswahl abgebrochen,
    // die Quelldatei gewählt oder das Schreiben fehlgeschlagen ist. Änderungen bleiben in Ed[].
    while F.ShowModal = mrOk do
    begin
      for I := 0 to 4 do V[I] := Ed[I].Text;
      D := TSaveDialog.Create(F);
      try
        D.Filter := 'PDF (*.pdf)|*.pdf'; D.DefaultExt := 'pdf';
        D.Options := [ofOverwritePrompt, ofPathMustExist];
        D.FileName := ChangeFileExt(SourceFile, '') + '_metadata.pdf';
        if not D.Execute then Continue;
        if SameText(ExpandFileName(SourceFile), ExpandFileName(D.FileName)) then
        begin
          if English then
            MessageDlg('The PDF currently open in the Viewer cannot be overwritten directly. Choose a different file or close the PDF first.', mtWarning, [mbOK], 0)
          else
            MessageDlg('Die aktuell im Viewer geöffnete PDF kann nicht direkt überschrieben werden. Bitte wählen Sie eine andere Datei oder schließen Sie die PDF zuerst.', mtWarning, [mbOK], 0);
          Continue;
        end;
        try
          AppendMetadata(SourceFile, D.FileName, V);
          Result := True;
          if English then ShowMessage('Metadata saved to: ' + D.FileName)
          else ShowMessage('Metadaten gespeichert: ' + D.FileName);
          Break;
        except
          on E: Exception do
          begin
            MessageDlg(MetadataErrorText(E.Message, English), mtError, [mbOK], 0);
          end;
        end;
      finally D.Free; end;
    end;
  finally F.Free; end;
end;

end.
