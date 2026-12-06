unit uPDFPortableAttachments;
interface
uses
  uPDFLanguage,
  Winapi.Windows, Winapi.ShellAPI, System.SysUtils, System.Classes,
  System.JSON, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, Vcl.ExtCtrls,
  Vcl.Dialogs, Vcl.Buttons, uPDFModernDialogs, Vcl.ComCtrls, Vcl.Graphics, Vcl.Menus, Math,
  uPDFBrowserForm, uPDFTabsForm, uPDFAttachmentTemp, System.Threading;

procedure InitPDFTabAttachments(const AFileName: string; APDF: TPDFBrowserForm);
procedure ShowPDFEmbeddedAttachments(const PDFFileName: string;
  PDFForm: TForm; AttachmentsButton: TBitBtn);

implementation
uses System.Types;

type
  TPDFAttachmentNoticeForm = class(TForm)
  private
    FAttachmentList: TListBox;
    FInfoLabel: TLabel;
    FExtractButton, FRemoveButton: TButton;
    FOpenedPDFs: TStringList;
    FCloseButton: TButton;
    FSourcePDF: string;
    FPDFBrowser: TPDFBrowserForm;
    procedure UpdateAttachmentState(Sender: TObject);
    procedure DisplaySavedPDF(const AFileName: string);
    procedure NoticeFormClose(Sender: TObject; var Action: TCloseAction);
    procedure CloseButtonClick(Sender: TObject);
    procedure AttachmentKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure CloseButtonMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure ExtractButtonClick(Sender: TObject);
    procedure AttachmentDoubleClick(Sender: TObject);
    procedure HideAfterAttachmentOpen;
    procedure AddButtonClick(Sender: TObject);
    procedure RemoveButtonClick(Sender: TObject);
    procedure UpdatePosition(PDFForm: TForm);
  public
    constructor CreateNotice(AOwner: TComponent; const AttachmentNames: TStrings; PDFForm: TForm; const PDFFileName: string);
    destructor Destroy; override;
  end;


function FPDF_LoadDocument(FileName, Password: PAnsiChar): Pointer; stdcall; external 'pdfium.dll';
procedure FPDF_CloseDocument(Doc: Pointer); stdcall; external 'pdfium.dll';
function FPDFDoc_GetAttachmentCount(Doc: Pointer): Integer; stdcall; external 'pdfium.dll';
function FPDFDoc_GetAttachment(Doc: Pointer; Index: Integer): Pointer; stdcall; external 'pdfium.dll';
function FPDFAttachment_GetFile(Attachment, Buffer: Pointer; BufferLen: Cardinal;
  var OutBufLen: Cardinal): LongBool; stdcall; external 'pdfium.dll';

function FPDFAttachment_GetName(Attachment, Buffer: Pointer; BufLen: Cardinal): Cardinal; stdcall; external 'pdfium.dll';
function FPDFDoc_AddAttachment(Doc: Pointer; Name: PWideChar): Pointer; stdcall; external 'pdfium.dll';
function FPDFDoc_DeleteAttachment(Doc: Pointer; Index: Integer): LongBool; stdcall; external 'pdfium.dll';
function FPDFAttachment_SetFile(Attachment, Doc, Buffer: Pointer; Len: Cardinal): LongBool; stdcall; external 'pdfium.dll';

type
  PAttachmentWriter = ^TAttachmentWriter;
  TAttachmentWriteBlock = function(Writer: PAttachmentWriter; Data: Pointer; Size: Cardinal): Integer; cdecl;
  TAttachmentWriter = record
    Version: Integer;
    WriteBlock: TAttachmentWriteBlock;
    Stream: TStream;
  end;

function FPDF_SaveAsCopy(Doc: Pointer; Writer: PAttachmentWriter; Flags: Integer): Integer; stdcall; external 'pdfium.dll';

function AttachmentWriteBlock(Writer: PAttachmentWriter; Data: Pointer; Size: Cardinal): Integer; cdecl;
begin
  Result := 0;
  try
    if (Writer <> nil) and (Writer^.Stream <> nil) and
       (Writer^.Stream.Write(Data^, Size) = Integer(Size)) then Result := 1;
  except
    Result := 0;
  end;
end;

function PDFiumAttachmentNames(const SourcePDF: string; Names: TStrings): Boolean;
var
  Doc, Attachment: Pointer;
  PathUTF8: UTF8String;
  I: Integer;
  Needed: Cardinal;
  NameBuffer: TBytes;
  Name: string;
begin
  Result := False;
  Names.Clear;
  PathUTF8 := UTF8Encode(SourcePDF);
  Doc := FPDF_LoadDocument(PAnsiChar(PathUTF8), nil);
  if Doc = nil then Exit;
  try
    for I := 0 to FPDFDoc_GetAttachmentCount(Doc) - 1 do
    begin
      Attachment := FPDFDoc_GetAttachment(Doc, I);
      if Attachment = nil then Exit;
      Needed := FPDFAttachment_GetName(Attachment, nil, 0);
      if (Needed < 2) or (Needed > 65536) or (Needed mod 2 <> 0) then Exit;
      SetLength(NameBuffer, Needed);
      if FPDFAttachment_GetName(Attachment, @NameBuffer[0], Needed) <> Needed then Exit;
      Name := PWideChar(@NameBuffer[0]);
      Names.Add(Name);
    end;
    Result := True;
  finally
    FPDF_CloseDocument(Doc);
  end;
end;

function PDFiumChangeAttachments(const SourcePDF, TargetPDF: string;
  FilesToAdd: TStrings; IndicesToDelete: TList): Boolean;
var
  Doc, Attachment, CheckDoc: Pointer;
  PathUTF8, CheckUTF8: UTF8String;
  I, Index, Expected: Integer;
  Data: TBytes;
  FS: TFileStream;
  W: TAttachmentWriter;
  Saved: Boolean;
begin
  Result := False;
  PathUTF8 := UTF8Encode(SourcePDF);
  Doc := FPDF_LoadDocument(PAnsiChar(PathUTF8), nil);
  if Doc = nil then Exit;
  try
    Expected := FPDFDoc_GetAttachmentCount(Doc);
    if IndicesToDelete <> nil then
      for I := IndicesToDelete.Count - 1 downto 0 do
      begin
        Index := NativeInt(IndicesToDelete[I]);
        if (Index < 0) or (Index >= FPDFDoc_GetAttachmentCount(Doc)) or
           not FPDFDoc_DeleteAttachment(Doc, Index) then Exit;
        Dec(Expected);
      end;
    if FilesToAdd <> nil then
      for I := 0 to FilesToAdd.Count - 1 do
      begin
        FS := TFileStream.Create(FilesToAdd[I], fmOpenRead or fmShareDenyWrite);
        try
          if FS.Size > High(Integer) then Exit;
          SetLength(Data, Integer(FS.Size));
          if Length(Data) > 0 then FS.ReadBuffer(Data[0], Length(Data));
        finally
          FS.Free;
        end;
        Attachment := FPDFDoc_AddAttachment(Doc, PWideChar(ExtractFileName(FilesToAdd[I])));
        if Attachment = nil then Exit;
        if Length(Data) > 0 then
          Saved := FPDFAttachment_SetFile(Attachment, Doc, @Data[0], Cardinal(Length(Data)))
        else
          Saved := FPDFAttachment_SetFile(Attachment, Doc, nil, 0);
        if not Saved then Exit;
        Inc(Expected);
      end;
    FillChar(W, SizeOf(W), 0);
    W.Version := 1;
    W.WriteBlock := AttachmentWriteBlock;
    W.Stream := TFileStream.Create(TargetPDF, fmCreate);
    try
      Saved := FPDF_SaveAsCopy(Doc, @W, 0) <> 0;
    finally
      W.Stream.Free;
    end;
    if not Saved then Exit;
  finally
    FPDF_CloseDocument(Doc);
  end;
  CheckUTF8 := UTF8Encode(TargetPDF);
  CheckDoc := FPDF_LoadDocument(PAnsiChar(CheckUTF8), nil);
  if CheckDoc = nil then Exit;
  try
    Result := FPDFDoc_GetAttachmentCount(CheckDoc) = Expected;
  finally
    FPDF_CloseDocument(CheckDoc);
  end;
  if not Result then Winapi.Windows.DeleteFile(PChar(TargetPDF));
end;


function PDFiumExtractAttachment(const SourcePDF: string; Index: Integer;
  const TargetFile: string): Boolean;
var
  Doc, Attachment: Pointer;
  Utf8Name: UTF8String;
  Needed, Written: Cardinal;
  Data: TBytes;
  Stream: TFileStream;
begin
  Result := False;
  if (Index < 0) or not FileExists(SourcePDF) then Exit;
  Utf8Name := UTF8Encode(SourcePDF);
  Doc := FPDF_LoadDocument(PAnsiChar(Utf8Name), nil);
  if Doc = nil then Exit;
  try
    if Index >= FPDFDoc_GetAttachmentCount(Doc) then Exit;
    Attachment := FPDFDoc_GetAttachment(Doc, Index);
    if Attachment = nil then Exit;
    Needed := 0;
    if not FPDFAttachment_GetFile(Attachment, nil, 0, Needed) then Exit;
    if Needed > 512 * 1024 * 1024 then Exit;
    SetLength(Data, Integer(Needed));
    Written := 0;
    if (Needed > 0) and
       (not FPDFAttachment_GetFile(Attachment, @Data[0], Needed, Written) or
        (Written <> Needed)) then Exit;
    Stream := TFileStream.Create(TargetFile, fmCreate);
    try
      if Needed > 0 then Stream.WriteBuffer(Data[0], Needed);
      Result := True;
    finally
      Stream.Free;
    end;
  finally
    FPDF_CloseDocument(Doc);
  end;
end;



constructor TPDFAttachmentNoticeForm.CreateNotice(
  AOwner: TComponent;
  const AttachmentNames: TStrings;
  PDFForm: TForm;
  const PDFFileName: string);
var
  InfoLabel: TLabel;
  HeaderPanel: TPanel;
  BottomPanel: TPanel;
  ExtractButton, AddButton, RemoveButton: TButton;
  WorkArea: TRect;
  AvailableHeight: Integer;
  Dpi: Integer;
  function Px(Value: Integer): Integer;
  begin
    Result := MulDiv(Value, Dpi, 96);
  end;
begin
  inherited CreateNew(AOwner);
  Scaled := False;
  Dpi := Screen.PixelsPerInch;
  if Assigned(PDFForm) then Dpi := PDFForm.CurrentPPI;
  KeyPreview := True;
  OnKeyDown := AttachmentKeyDown;

  FSourcePDF := PDFFileName;
  FPDFBrowser := nil;
  if PDFForm is TPDFBrowserForm then
    FPDFBrowser := TPDFBrowserForm(PDFForm);

  Caption := Tr('Eingebettete PDF-Anlagen');
  BorderStyle := bsDialog;
  BorderIcons := []; // Kein unzuverlaessiges natives Schliessen-Kreuz
  Position := poDesigned;
  DoubleBuffered := True;
  FormStyle := fsNormal;
  OnClose := NoticeFormClose;

  Width := Px(360);
  Height := Px(310);

  Constraints.MinWidth := Px(220);
  Constraints.MinHeight := Px(160);

  // Separater Kopfbereich: Text und X liegen nebeneinander,
  // damit sich die Steuerelemente nicht gegenseitig ueberdecken.
  HeaderPanel := TPanel.Create(Self);
  HeaderPanel.Parent := Self;
  HeaderPanel.Align := alNone;
  HeaderPanel.BevelOuter := bvNone;
  HeaderPanel.SetBounds(0, 0, ClientWidth, Px(52));
  HeaderPanel.Anchors := [akLeft, akTop, akRight];

  InfoLabel := TLabel.Create(Self);
  FInfoLabel := InfoLabel;
  InfoLabel.Parent := HeaderPanel;
  InfoLabel.AutoSize := False;
  InfoLabel.WordWrap := True;
  InfoLabel.SetBounds(Px(10), Px(9), ClientWidth - Px(55), Px(38));
  InfoLabel.Anchors := [akLeft, akTop, akRight];
  if (AttachmentNames = nil) or (AttachmentNames.Count = 0) then
    InfoLabel.Caption :=
      Tr('Diese PDF-Datei enthält keine eingebetteten Anlagen.')
  else
    InfoLabel.Caption :=
      Tr('Doppelklick: Anlage öffnen.') + sLineBreak +
      Tr('PDFs im neuen Tab, andere mit Windows öffnen.');

  // Bedienleiste unten.
  BottomPanel := TPanel.Create(Self);
  BottomPanel.Parent := Self;
  BottomPanel.Align := alBottom;
  BottomPanel.Height := Px(44);
  BottomPanel.BevelOuter := bvNone;

  ExtractButton := TButton.Create(Self);
  FExtractButton := ExtractButton;
  ExtractButton.Parent := BottomPanel;
  ExtractButton.Caption := Tr('Extrahieren');
  ExtractButton.SetBounds(Px(224), Px(8), Px(100), Px(28));
  ExtractButton.Anchors := [akLeft, akTop];
  ExtractButton.OnClick := ExtractButtonClick;

  AddButton := TButton.Create(Self);
  AddButton.Parent := BottomPanel;
  AddButton.Caption := Tr('Hinzufügen');
  AddButton.SetBounds(Px(8), Px(8), Px(100), Px(28));
  AddButton.Anchors := [akLeft, akTop];
  AddButton.OnClick := AddButtonClick;

  RemoveButton := TButton.Create(Self);
  FRemoveButton := RemoveButton;
  RemoveButton.Parent := BottomPanel;
  RemoveButton.Caption := Tr('Entfernen');
  RemoveButton.SetBounds(Px(116), Px(8), Px(100), Px(28));
  RemoveButton.Anchors := [akLeft, akTop];
  RemoveButton.OnClick := RemoveButtonClick;

  // Eigenes X im Kopfbereich, nicht auf dem Text.
  FCloseButton := TButton.Create(Self);
  FCloseButton.Parent := HeaderPanel;
  FCloseButton.Caption := '×';
  FCloseButton.Hint := Tr('Anlagenfenster schließen');
  FCloseButton.ShowHint := True;
  FCloseButton.SetBounds(ClientWidth - Px(37), Px(10), Px(27), Px(27));
  FCloseButton.Anchors := [akTop, akRight];
  FCloseButton.OnClick := CloseButtonClick;
  FCloseButton.OnMouseDown := CloseButtonMouseDown;

  // Anlagenliste in der Mitte.
  FAttachmentList := TListBox.Create(Self);
  FAttachmentList.Parent := Self;
  FAttachmentList.Align := alClient;
  FAttachmentList.ItemHeight := Px(20);
  FAttachmentList.MultiSelect := True;
  FAttachmentList.ExtendedSelect := True;
  FAttachmentList.OnDblClick := AttachmentDoubleClick;
  FAttachmentList.OnClick := UpdateAttachmentState;
  FOpenedPDFs := TStringList.Create;

  if AttachmentNames <> nil then
    FAttachmentList.Items.Assign(AttachmentNames);

  // Ausrichtung ausführen und anschließend Kopf- und Fußbereich
  // ausdrücklich vor die alClient-Liste legen. Dadurch können die
  // Liste und ihre Fensterfläche die Schaltflächen nicht überdecken.
  Realign;
  BottomPanel.BringToFront;
  InfoLabel.BringToFront;
  Realign;

  // Extrahieren und Entfernen sind nur bei vorhandenen
  // Listeneinträgen sinnvoll. Hinzufügen bleibt immer möglich.
  ApplyPDFDialogDesign(Self);
  UpdateAttachmentState(nil);
  AddButton.Enabled := True;

  // Bildschirmarbeitsbereich ermitteln.
  if Assigned(PDFForm) then
    WorkArea := Screen.MonitorFromWindow(
      PDFForm.Handle).WorkareaRect
  else
    WorkArea := Screen.WorkAreaRect;

  // Bildschirmarbeitsbereich ermitteln.
  if Assigned(PDFForm) then
    WorkArea := Screen.MonitorFromWindow(
      PDFForm.Handle).WorkareaRect
  else
    WorkArea := Screen.WorkAreaRect;

  // Kompakte Ausgangsgeometrie. Beim Einblenden positioniert
  // TPDFBrowserForm.UpdateAttachmentWindowPosition das Fenster exakt
  // innerhalb des PDF-Anzeigebereichs (mit 12 px Innenabstand).
  if Assigned(PDFForm) then
  begin
    Left := PDFForm.Left + 12;
    Top := PDFForm.Top + 30;
  end
  else
  begin
    Left := WorkArea.Left + 12;
    Top := WorkArea.Top + 12;
  end;

  // Explizite Geometrie fuer Liste und Fussleiste.
  HeaderPanel.Align := alNone;
  HeaderPanel.SetBounds(0, 0, ClientWidth, Px(52));
  HeaderPanel.Anchors := [akLeft, akTop, akRight];
  HeaderPanel.BringToFront;
  FCloseButton.BringToFront;

  BottomPanel.Align := alNone;
  BottomPanel.SetBounds(0, ClientHeight - Px(44), ClientWidth, Px(44));
  BottomPanel.Anchors := [akLeft, akRight, akBottom];

  FAttachmentList.Align := alNone;
  FAttachmentList.SetBounds(Px(8), Px(56), ClientWidth - Px(16),
    Max(Px(30), ClientHeight - Px(104)));
  FAttachmentList.Anchors := [akLeft, akTop, akRight, akBottom];

  HeaderPanel.Visible := True;
  BottomPanel.Visible := True;
  FAttachmentList.Visible := True;

end;

procedure TPDFAttachmentNoticeForm.UpdateAttachmentState(Sender: TObject);
begin
  if not Assigned(FAttachmentList) then Exit;
  if FAttachmentList.Items.Count = 0 then
    FInfoLabel.Caption := Tr('Diese PDF-Datei enthält keine eingebetteten Anlagen.')
  else
    FInfoLabel.Caption := Tr('Doppelklick: Anlage öffnen.') + sLineBreak +
      Tr('PDFs im neuen Tab, andere mit Windows öffnen.');
  FExtractButton.Enabled := FAttachmentList.SelCount > 0;
  FRemoveButton.Enabled := FAttachmentList.SelCount > 0;
end;

procedure TPDFAttachmentNoticeForm.DisplaySavedPDF(const AFileName: string);
var
  Tab: TTabSheet;
  Names: TStringList;
begin
  Names := TStringList.Create;
  try
    if PDFiumAttachmentNames(AFileName, Names) then
      FAttachmentList.Items.Assign(Names)
    else
      FAttachmentList.Items.Clear;
  finally
    Names.Free;
  end;
  UpdateAttachmentState(nil);
  if not Assigned(FPDFBrowser) or not FileExists(AFileName) then Exit;
  // Die neue PDF im vorhandenen Register laden, nicht in einem neuen Tab.
  FPDFBrowser.OpenSavedPDF(AFileName, FAttachmentList.Items.Count > 0);
  if FPDFBrowser.Parent is TTabSheet then
  begin
    Tab := TTabSheet(FPDFBrowser.Parent);
    Tab.Caption := ExtractFileName(AFileName);
    Tab.Hint := AFileName;
  end;
end;

destructor TPDFAttachmentNoticeForm.Destroy;
begin
  FOpenedPDFs.Free;
  inherited;
end;

procedure TPDFAttachmentNoticeForm.AttachmentKeyDown(Sender: TObject;
  var Key: Word; Shift: TShiftState);
begin
  if (Key = VK_ESCAPE) and (Shift = []) then
  begin
    ShowWindow(Handle, SW_HIDE);
    SetWindowPos(Handle, HWND_NOTOPMOST, 0, 0, 0, 0,
      SWP_NOMOVE or SWP_NOSIZE or SWP_NOACTIVATE);
    Key := 0;
  end;
end;

procedure TPDFAttachmentNoticeForm.CloseButtonClick(Sender: TObject);
begin
  // Direkt ueber das Windows-Fensterhandle ausblenden.
  ShowWindow(Handle, SW_HIDE);
end;

procedure TPDFAttachmentNoticeForm.CloseButtonMouseDown(Sender: TObject;
  Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  if Button = mbLeft then
    ShowWindow(Handle, SW_HIDE);
end;

procedure TPDFAttachmentNoticeForm.NoticeFormClose(Sender: TObject;
  var Action: TCloseAction);
begin
  // Das Fenster wird über den PDF-Button wieder eingeblendet.
  Action := caHide;
end;

// Fenster nach erfolgreichem Oeffnen zuverlaessig ausblenden.
// Die Instanz bleibt fuer die Anlagen-Schaltflaeche erhalten.
procedure TPDFAttachmentNoticeForm.HideAfterAttachmentOpen;
begin
  ShowWindow(Handle, SW_HIDE);
  Hide;
end;

procedure TPDFAttachmentNoticeForm.AttachmentDoubleClick(Sender: TObject);
var
  Index: Integer;
  Name, Ext, TargetFile, TempBase: string;
  TempDir: array[0..MAX_PATH] of Char;
  TempName: array[0..MAX_PATH] of Char;
  PDF: TPDFBrowserForm;
  Viewer: TPDFTabsForm;
  OpenResult: HINST;
begin
  Index := FAttachmentList.ItemIndex;
  if (Index < 0) or (FSourcePDF = '') or not FileExists(FSourcePDF) then Exit;
  Name := ExtractFileName(FAttachmentList.Items[Index]);
  Ext := LowerCase(ExtractFileExt(Name));
  Viewer := PDFTabsWindow;

  // Bereits geoeffnete PDF-Anlage nur aktivieren.
  if (Ext = '.pdf') and (Viewer <> nil) and Assigned(FOpenedPDFs) and
     (Index < FOpenedPDFs.Count) and FileExists(FOpenedPDFs[Index]) and
     Viewer.ActivateExistingPDF(FOpenedPDFs[Index]) then
  begin
    HideAfterAttachmentOpen;
    Exit;
  end;

  if (Ext = '.pdf') and ((Viewer = nil) or not Assigned(FPDFBrowser) or
     not (FPDFBrowser.Parent is TTabSheet)) then Exit;

  // Aus PDF-Anlagen niemals Programme oder Skripte direkt ausfuehren.
  if (Ext = '.exe') or (Ext = '.com') or (Ext = '.bat') or
     (Ext = '.cmd') or (Ext = '.ps1') or (Ext = '.vbs') or
     (Ext = '.vbe') or (Ext = '.js') or (Ext = '.jse') or
     (Ext = '.wsf') or (Ext = '.wsh') or (Ext = '.scr') or
     (Ext = '.pif') or (Ext = '.msi') or (Ext = '.msp') or
     (Ext = '.hta') or (Ext = '.lnk') or (Ext = '.url') then
  begin
    PDFModernMessageDlg(Tr('Diese Anlage kann aus Sicherheitsgründen nicht direkt gestartet werden.') +
      sLineBreak + Tr('Verwenden Sie bei Bedarf die Schaltfläche Extrahieren.'),
      mtWarning, [mbOK], 0);
    Exit;
  end;

  if Ext <> '.pdf' then
  begin
    if SameText(PDFLanguage, 'en') then
    begin
      if PDFModernMessageDlg('Open the attachment?' + sLineBreak + sLineBreak +
        '"' + Name + '"' + sLineBreak + sLineBreak +
        'with the associated Windows application?' + sLineBreak + sLineBreak +
        'Security notice: Only open attachments from trusted PDF files.',
        mtConfirmation, [mbYes, mbNo], 0) <> mrYes then Exit;
    end
    else
    begin
      if PDFModernMessageDlg('Die Anlage öffnen?' + sLineBreak + sLineBreak +
        '"' + Name + '"' + sLineBreak + sLineBreak +
        'mit dem zugeordneten Windows-Programm öffnen?' + sLineBreak + sLineBreak +
        'Sicherheitshinweis: Öffnen Sie nur Anlagen aus vertrauenswürdigen PDF-Dateien.',
        mtConfirmation, [mbYes, mbNo], 0) <> mrYes then Exit;
    end;
  end;

  if GetTempPath(MAX_PATH, TempDir) = 0 then Exit;
  if GetTempFileName(TempDir, 'FPA', 0, TempName) = 0 then Exit;
  TempBase := IncludeTrailingPathDelimiter(string(TempDir)) +
    'FreePDF64_Attachment_' + ExtractFileName(ChangeFileExt(string(TempName), ''));
  DeleteFile(string(TempName));
  // Die Endung beibehalten, damit Windows die passende Anwendung findet.
  TargetFile := TempBase + Ext;
  if Ext = '' then TargetFile := TempBase + '.bin';
  if (not PDFiumExtractAttachment(FSourcePDF, Index, TargetFile)) or
     not FileExists(TargetFile) then
  begin
    DeleteFile(TargetFile);
    PDFModernMessageDlg(Tr('Die Anlage konnte nicht extrahiert werden.'), mtError, [mbOK], 0);
    Exit;
  end;

  RegisterPDFAttachmentTemp(TargetFile);

  if Ext <> '.pdf' then
  begin
    OpenResult := ShellExecute(Handle, 'open', PChar(TargetFile), nil, nil, SW_SHOWNORMAL);
    if NativeInt(OpenResult) <= 32 then
    begin
      ReleasePDFAttachmentTemp(TargetFile);
      PDFModernMessageDlg(Tr('Für diese Anlage konnte kein zugeordnetes Windows-Programm gestartet werden.'),
        mtError, [mbOK], 0);
      Exit;
    end;
    HideAfterAttachmentOpen;
    Exit;
  end;

  PDF := TPDFBrowserForm.Create(nil);
  try
    PDF.PDFFileName := TargetFile;
    PDF.StandalonePDFMode := False;
    Viewer.AddAttachmentPDF(PDF, FPDFBrowser);
    if PDF.Parent is TTabSheet then
      TTabSheet(PDF.Parent).Caption := Name;
    while FOpenedPDFs.Count <= Index do FOpenedPDFs.Add('');
    FOpenedPDFs[Index] := TargetFile;
    HideAfterAttachmentOpen;
  except
    PDF.Free;
    ReleasePDFAttachmentTemp(TargetFile);
    raise;
  end;
end;

procedure TPDFAttachmentNoticeForm.ExtractButtonClick(Sender: TObject);
var
  Destination, TargetFile, BaseName: string;
  SaveDialog: TSaveDialog;
  FolderDialog: TFileOpenDialog;
  I, CountSelected, CountDone: Integer;
begin
  CountSelected := 0;
  for I := 0 to FAttachmentList.Items.Count - 1 do
    if FAttachmentList.Selected[I] then Inc(CountSelected);
  if CountSelected = 0 then
  begin
    PDFModernMessageDlg(Tr('Bitte zuerst eine oder mehrere Anlagen markieren.'), mtInformation, [mbOK], 0);
    Exit;
  end;
  if (FSourcePDF = '') or not FileExists(FSourcePDF) then
  begin
    PDFModernMessageDlg(Tr('Die zugehörige PDF-Datei wurde nicht gefunden.'), mtError, [mbOK], 0);
    Exit;
  end;
  Destination := '';
  if CountSelected = 1 then
  begin
    SaveDialog := TSaveDialog.Create(Self);
    try
      SaveDialog.Title := Tr('PDF-Anlage extrahieren');
      for I := 0 to FAttachmentList.Items.Count - 1 do
        if FAttachmentList.Selected[I] then
          SaveDialog.FileName := ExtractFileName(FAttachmentList.Items[I]);
      SaveDialog.Filter := Tr('Alle Dateien (*.*)|*.*');
      SaveDialog.Options := SaveDialog.Options + [ofPathMustExist, ofOverwritePrompt, ofEnableSizing];
      if not SaveDialog.Execute then Exit;
      Destination := SaveDialog.FileName;
    finally
      SaveDialog.Free;
    end;
  end
  else
  begin
    FolderDialog := TFileOpenDialog.Create(Self);
    try
      FolderDialog.Title := Tr('Zielordner für markierte PDF-Anlagen wählen');
      FolderDialog.Options := FolderDialog.Options + [fdoPickFolders, fdoPathMustExist];
      if not FolderDialog.Execute then Exit;
      Destination := FolderDialog.FileName;
    finally
      FolderDialog.Free;
    end;
  end;

  CountDone := 0;
  for I := 0 to FAttachmentList.Items.Count - 1 do
  begin
    if not FAttachmentList.Selected[I] then Continue;
    if CountSelected = 1 then
      TargetFile := Destination
    else
    begin
      BaseName := ExtractFileName(FAttachmentList.Items[I]);
      if BaseName = '' then BaseName := 'Anlage_' + IntToStr(I + 1);
      TargetFile := IncludeTrailingPathDelimiter(Destination) + BaseName;
      if FileExists(TargetFile) then
      begin
        if PDFModernMessageDlg(Tr('Datei existiert bereits:') + sLineBreak + TargetFile +
          sLineBreak + Tr('Überschreiben?'), mtConfirmation, [mbYes, mbNo], 0) <> mrYes then
          Continue;
      end;
    end;
    if PDFiumExtractAttachment(FSourcePDF, I, TargetFile) then
    begin
      Inc(CountDone);

    end
    else
      PDFModernMessageDlg(Tr('Fehler beim Extrahieren von ') + FAttachmentList.Items[I] +
        '.', mtError, [mbOK], 0);
  end;
  PDFModernMessageDlg(IntToStr(CountDone) + ' von ' + IntToStr(CountSelected) +
    ' markierten Anlagen extrahiert.', mtInformation, [mbOK], 0);
end;

procedure TPDFAttachmentNoticeForm.AddButtonClick(Sender: TObject);
var
  OpenDialog: TOpenDialog;
  SaveDialog: TSaveDialog;
  NewPDF: string;
  I: Integer;
  SelectedFiles: TStringList;
begin
  if (FSourcePDF = '') or not FileExists(FSourcePDF) then
  begin
    PDFModernMessageDlg(Tr('Die zugehörige PDF-Datei wurde nicht gefunden.'),
      mtError, [mbOK], 0);
    Exit;
  end;

  SelectedFiles := TStringList.Create;
  try
    OpenDialog := TOpenDialog.Create(Self);
    try
      OpenDialog.Title := Tr('Dateien als PDF-Anlagen auswählen');
      OpenDialog.InitialDir := ExtractFilePath(FSourcePDF);
      OpenDialog.Filter := Tr('Alle Dateien (*.*)|*.*');
      OpenDialog.Options := OpenDialog.Options +
        [ofAllowMultiSelect, ofFileMustExist, ofPathMustExist, ofEnableSizing];
      if not OpenDialog.Execute then Exit;
      SelectedFiles.Assign(OpenDialog.Files);
    finally
      OpenDialog.Free;
    end;
    if SelectedFiles.Count = 0 then Exit;

    SaveDialog := TSaveDialog.Create(Self);
    try
      SaveDialog.Title := Tr('PDF mit zusätzlichen Anlagen speichern');
      SaveDialog.InitialDir := ExtractFilePath(FSourcePDF);
      if PDFLanguage = 'en' then
        SaveDialog.FileName := ChangeFileExt(ExtractFileName(FSourcePDF), '') + '_with_attachments.pdf'
      else
        SaveDialog.FileName := ChangeFileExt(ExtractFileName(FSourcePDF), '') + '_mit_Anlagen.pdf';
      SaveDialog.Filter := Tr('PDF-Dateien (*.pdf)|*.pdf');
      SaveDialog.DefaultExt := 'pdf';
      SaveDialog.Options := SaveDialog.Options + [ofPathMustExist, ofOverwritePrompt, ofEnableSizing];
      if not SaveDialog.Execute then Exit;
      NewPDF := SaveDialog.FileName;
    finally
      SaveDialog.Free;
    end;

    if SameText(ExpandFileName(NewPDF), ExpandFileName(FSourcePDF)) then
    begin
      PDFModernMessageDlg(Tr('Bitte einen anderen Dateinamen als die Ausgangs-PDF wählen.'),
        mtInformation, [mbOK], 0);
      Exit;
    end;

    if not PDFiumChangeAttachments(FSourcePDF, NewPDF, SelectedFiles, nil) then
    begin
      PDFModernMessageDlg(Tr('Die Anlagen konnten nicht hinzugefügt werden.'),
        mtError, [mbOK], 0);
      Exit;
    end;

    FSourcePDF := NewPDF;
    for I := 0 to SelectedFiles.Count - 1 do
      FAttachmentList.Items.Add(ExtractFileName(SelectedFiles[I]));
    DisplaySavedPDF(NewPDF);
    PDFModernMessageDlg(IntToStr(SelectedFiles.Count) + Tr(' Anlage(n) wurden hinzugefügt:') +
      sLineBreak + sLineBreak + ExtractFilePath(NewPDF) + ExtractFileName(NewPDF), mtInformation, [mbOK], 0);
  finally
    SelectedFiles.Free;
  end;
end;

procedure TPDFAttachmentNoticeForm.UpdatePosition(PDFForm: TForm);
var
  WorkArea: TRect;
begin
  if not Assigned(PDFForm) then
    Exit;

  WorkArea := Screen.MonitorFromWindow(
    PDFForm.Handle).WorkareaRect;

  // Linken Rand der PDFForm übernehmen.
  Left := PDFForm.Left;

  // Anlagenfenster innerhalb des Bildschirmbereichs halten.
  if Left < WorkArea.Left then
    Left := WorkArea.Left;

  if Left + Width > WorkArea.Right then
    Left := WorkArea.Right - Width;
end;

procedure TPDFAttachmentNoticeForm.RemoveButtonClick(Sender: TObject);
var
  NewPDF: string;
  DeleteIndices: TList;
  SaveDialog: TSaveDialog;
  I, CountSelected: Integer;
begin
  CountSelected := 0;
  for I := 0 to FAttachmentList.Items.Count - 1 do
    if FAttachmentList.Selected[I] then Inc(CountSelected);
  if CountSelected = 0 then
  begin
    PDFModernMessageDlg(Tr('Bitte zuerst eine oder mehrere Anlagen markieren.'), mtInformation, [mbOK], 0);
    Exit;
  end;
  if (FSourcePDF = '') or not FileExists(FSourcePDF) then
  begin
    PDFModernMessageDlg(Tr('Die zugehörige PDF-Datei wurde nicht gefunden.'), mtError, [mbOK], 0);
    Exit;
  end;
  if PDFModernMessageDlg(IntToStr(CountSelected) + Tr(' markierte Anlage(n) aus der PDF entfernen?'),
    mtConfirmation, [mbYes, mbNo], 0) <> mrYes then Exit;

  SaveDialog := TSaveDialog.Create(Self);
  try
    SaveDialog.Title := Tr('PDF ohne die markierten Anlagen speichern');
    SaveDialog.InitialDir := ExtractFilePath(FSourcePDF);
    if PDFLanguage = 'en' then
      SaveDialog.FileName := ChangeFileExt(ExtractFileName(FSourcePDF), '') + '_without_attachments.pdf'
    else
      SaveDialog.FileName := ChangeFileExt(ExtractFileName(FSourcePDF), '') + '_ohne_Anlagen.pdf';
    SaveDialog.Filter := Tr('PDF-Dateien (*.pdf)|*.pdf');
    SaveDialog.DefaultExt := 'pdf';
    SaveDialog.Options := SaveDialog.Options + [ofPathMustExist, ofOverwritePrompt, ofEnableSizing];
    if not SaveDialog.Execute then Exit;
    NewPDF := SaveDialog.FileName;
  finally
    SaveDialog.Free;
  end;
  if SameText(ExpandFileName(NewPDF), ExpandFileName(FSourcePDF)) then
  begin
    PDFModernMessageDlg(Tr('Die Quelldatei darf nicht überschrieben werden.'), mtError, [mbOK], 0);
    Exit;
  end;

  DeleteIndices := TList.Create;
  try
    for I := 0 to FAttachmentList.Items.Count - 1 do
      if FAttachmentList.Selected[I] then DeleteIndices.Add(Pointer(NativeInt(I)));
    if not PDFiumChangeAttachments(FSourcePDF, NewPDF, nil, DeleteIndices) then
    begin
      PDFModernMessageDlg(Tr('Anlagen konnten nicht entfernt werden.'),
        mtError, [mbOK], 0);
      Exit;
    end;
  finally
    DeleteIndices.Free;
  end;

  FSourcePDF := NewPDF;
  for I := FAttachmentList.Items.Count - 1 downto 0 do
    if FAttachmentList.Selected[I] then FAttachmentList.Items.Delete(I);
  DisplaySavedPDF(NewPDF);
  PDFModernMessageDlg(Tr('PDF mit entfernten Anlagen gespeichert:') +
    sLineBreak + sLineBreak + ExtractFilePath(NewPDF) + ExtractFileName(NewPDF), mtInformation, [mbOK], 0);
end;

procedure ShowPDFEmbeddedAttachmentsPrepared(const PDFFileName: string;
  PDFForm: TForm; AttachmentsButton: TBitBtn; PreparedNames: TStrings); forward;

procedure InitPDFTabAttachments(const AFileName: string; APDF: TPDFBrowserForm);
var
  BrowserHandle: HWND;
  FileNameCopy: string;
begin
  if (APDF = nil) or (not FileExists(AFileName)) then Exit;
  if (APDF.AttachmentWindowHandle <> 0) and
     IsWindow(APDF.AttachmentWindowHandle) then Exit;

  BrowserHandle := APDF.Handle;
  FileNameCopy := AFileName;
  // PDFium-Anlagenliste im Worker ermitteln, ohne VCL-Zugriffe.
  TThread.CreateAnonymousThread(
    procedure
    var
      Names: TStringList;
    begin
      Names := TStringList.Create;
      try
        PDFiumAttachmentNames(FileNameCopy, Names);
      except
        Names.Clear;
      end;
      // Kein APDF-Objekt im Callback festhalten: Fenster kann inzwischen
      // geschlossen sein. Handle und Dateiname werden erneut geprueft.
      TThread.Queue(nil, TThreadProcedure(
        procedure
        var
          Ctrl: TWinControl;
          Browser: TPDFBrowserForm;
        begin
          try
            Ctrl := FindControl(BrowserHandle);
            if not (Ctrl is TPDFBrowserForm) then Exit;
            Browser := TPDFBrowserForm(Ctrl);
            if not SameText(Browser.PDFFileName, FileNameCopy) then Exit;
            if (Browser.AttachmentWindowHandle <> 0) and
               IsWindow(Browser.AttachmentWindowHandle) then Exit;
            ShowPDFEmbeddedAttachmentsPrepared(FileNameCopy, Browser,
              Browser.FAttachmentsButton, Names);
          finally
            Names.Free;
          end;
        end));
    end).Start;
end;

// Prüft eine PDF-Datei mit PDFium auf eingebettete Anlagen und zeigt
// deren Namen in einem separaten, nicht-modalen Fenster an.
// Die PDF-Datei kann parallel im PDFForm betrachtet werden.
procedure ShowPDFEmbeddedAttachments(
  const PDFFileName: string;
  PDFForm: TForm;
  AttachmentsButton: TBitBtn);
begin
  ShowPDFEmbeddedAttachmentsPrepared(PDFFileName, PDFForm,
    AttachmentsButton, nil);
end;

procedure ShowPDFEmbeddedAttachmentsPrepared(
  const PDFFileName: string;
  PDFForm: TForm;
  AttachmentsButton: TBitBtn;
  PreparedNames: TStrings);
var
  AttachmentNames: TStringList;
  NoticeForm: TPDFAttachmentNoticeForm;
  SavedLeft, SavedTop: Integer;
  OldExStyle: Longint;
begin
  // Nur bei einer existierenden PDF fortfahren.
  if (ExtractFileExt(PDFFileName).ToLower <> '.pdf') or
     not FileExists(PDFFileName) then
    Exit;

  AttachmentNames := TStringList.Create;
  NoticeForm := nil;
  try
    if PreparedNames <> nil then
      AttachmentNames.Assign(PreparedNames)
    else
      PDFiumAttachmentNames(PDFFileName, AttachmentNames);

    // PDFium-Ergebnis nach Abschluss der asynchronen Anlagenerkennung
    // an den PDF-Tab melden. Nur hier steht die tatsaechliche Liste fest.
    if PDFForm is TPDFBrowserForm then
      TPDFBrowserForm(PDFForm).SetAttachmentIndicator(AttachmentNames.Count > 0);

    // Buttontext passend zur Anzahl der erkannten Anlagen setzen.
    if Assigned(AttachmentsButton) then
    begin
      AttachmentsButton.Caption := ''; // Symbol statt Text beibehalten
    end;

    // Das Formular immer erzeugen, auch bei einer leeren Liste.
    if Assigned(PDFForm) then
      NoticeForm := TPDFAttachmentNoticeForm.CreateNotice(
        PDFForm,
        AttachmentNames,
        PDFForm,
        PDFFileName)
    else
      NoticeForm := TPDFAttachmentNoticeForm.CreateNotice(
        Application,
        AttachmentNames,
        PDFForm,
        PDFFileName);


    if NoticeForm <> nil then
    begin
      try
        NoticeForm.Caption := Tr('Eingebettete PDF-Anlagen');
        NoticeForm.DoubleBuffered := True;
        NoticeForm.FormStyle := fsNormal;
        NoticeForm.WindowState := wsNormal;

        // Das Anlagenfenster gehoert zum PDF-Registerkartenfenster,
        // NICHT zum Hauptformular. So bleibt die PDF-Anzeige im Vordergrund,
        // wenn das Anlagenfenster ein- oder ausgeblendet wird.
        if (PDFForm is TPDFBrowserForm) and
           (PDFTabsWindow <> nil) then
        begin
          NoticeForm.PopupMode := pmExplicit;
          NoticeForm.PopupParent := PDFTabsWindow;
        end;

        // Ein Handle allein initialisiert die sichtbaren VCL-Kindfenster
        // nicht zuverlaessig. Die Form einmal regulaer ueber VCL zeigen
        // und sofort wieder verbergen. Dadurch erhalten ListBox und
        // Schaltflaechen ihre Fensterhandles und Sichtbarkeitszustaende.
        // Initialisierung ausserhalb des sichtbaren Desktops:
        // Show/Hide ist fuer die VCL-Kindfenster notwendig, darf aber
        // beim Oeffnen einer PDF nicht kurz auf dem Monitor aufblitzen.
        // Die eigentliche Position fuer den Anlagen-Button bleibt erhalten.
        SavedLeft := NoticeForm.Left;
        SavedTop := NoticeForm.Top;
        try
          NoticeForm.SetBounds(
            Screen.DesktopRect.Left - NoticeForm.Width - 100,
            Screen.DesktopRect.Top - NoticeForm.Height - 100,
            NoticeForm.Width, NoticeForm.Height);
          // Vollstaendig unsichtbar initialisieren: Auch wenn Windows
          // das Popup kurz an seine Owner-Position verschiebt, blitzt
          // durch AlphaBlendValue=0 kein Anlagenfenster auf.
          NoticeForm.AlphaBlend := True;
          NoticeForm.AlphaBlendValue := 0;
          try
            // Wie in der nachweislich funktionierenden aelteren Version:
            // VCL Show/Hide initialisiert ListBox und Buttons vollstaendig.
            // Das Fenster liegt waehrenddessen ausserhalb des sichtbaren Desktops
            // und ist transparent, sodass kein sichtbares Aufblitzen entsteht.
            // WS_EX_NOACTIVATE nur fuer die versteckte Initialisierung.
            // Danach den urspruenglichen Fensterstil wiederherstellen.
            OldExStyle := Winapi.Windows.GetWindowLong(NoticeForm.Handle, GWL_EXSTYLE);
            Winapi.Windows.SetWindowLong(NoticeForm.Handle, GWL_EXSTYLE,
              OldExStyle or WS_EX_NOACTIVATE);
            try
              // Die VCL muss ihre Steuerelemente regulaer initialisieren.
              // Solange die Form deaktiviert ist, kann sie beim Show
              // nicht den Fokus des Hauptfensters uebernehmen.
              NoticeForm.Enabled := False;
              try
                NoticeForm.Show;
                NoticeForm.Hide;
              finally
                NoticeForm.Enabled := True;
              end;
            finally
              Winapi.Windows.SetWindowLong(NoticeForm.Handle, GWL_EXSTYLE,
                OldExStyle);
            end;
          finally
            NoticeForm.AlphaBlend := False;
          end;
        finally
          NoticeForm.SetBounds(SavedLeft, SavedTop,
            NoticeForm.Width, NoticeForm.Height);
        end;

        // Erst nach der Initialisierung dem Browser zuordnen.
        if PDFForm is TPDFBrowserForm then
          TPDFBrowserForm(PDFForm).AttachmentWindowHandle :=
            NoticeForm.Handle;
      except
        NoticeForm.Free;
        NoticeForm := nil;
        raise;
      end;
    end;

  finally
    AttachmentNames.Free;
  end;
end;


end.
