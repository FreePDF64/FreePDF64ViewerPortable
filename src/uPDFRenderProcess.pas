unit uPDFRenderProcess;

interface

uses Winapi.Windows, System.SysUtils, System.Classes, System.Types, Vcl.Graphics;

const
  PDFRenderWorkerSwitch = '--fp64-render-worker-v1';

var
  PDFRenderWorkerEnabled: Boolean = False;

type
  TPDFRenderPoll = (rpPending, rpReady, rpFailed);
  PRenderExchange = ^TRenderExchange;
  TRenderExchange = record
    SourceHandle: UInt64;
    PageIndex, PageWidth, PageHeight, Rotation: Integer;
    Region: TRect;
    Cancel, Status, PixelLimit, NoNotes: Integer;
  end;

  // Nur im UI-Thread benutzt. PDFium und das Quelldokument des Workers
  // liegen dagegen vollstaendig in einem separaten Prozess.
  TPDFRenderProcess = class
  private
    FMap, FRequest, FDone, FProcess: THandle;
    FData: PRenderExchange;
    FPending, FAbandoned: Boolean;
    FStarted, FIdleSince: UInt64;
    FPixelLimit: Integer;
    FLastNoNotes: Boolean;
    function SameRequest(APage, AW, AH, ARotation: Integer; const R: TRect): Boolean;
  public
    constructor Create(ASource: THandle; AThumbnail: Boolean = False);
    destructor Destroy; override;
    procedure Cancel;
    procedure DiscardCancelled;
    function Expired: Boolean;
    function Poll(APage, AW, AH, ARotation: Integer; const R: TRect;
      ABitmap: TBitmap): TPDFRenderPoll;
    procedure ReuseRegion(APage, AW, AH: Integer; const AVisible: TRect; var R: TRect);
    property Pending: Boolean read FPending;
    property LastNoNotes: Boolean read FLastNoNotes;
  end;

procedure RunPDFRenderWorker(const AToken: string; AParentPID: Cardinal);

implementation

uses System.SyncObjs;

const
  PixelCapacity = 64 * 1024 * 1024;
  ThumbPixelCapacity = 2 * 1024 * 1024;
  WorkerOK = 1;
  WorkerCancelled = 2;
  WorkerFailed = 3;

type
  TReadBlock = function(AContext: Pointer; APosition: Cardinal;
    ABuffer: Pointer; ASize: Cardinal): Integer; cdecl;
  TFileAccess = record
    FileLen: Cardinal;
    GetBlock: TReadBlock;
    Context: Pointer;
  end;
  PWorkerPauseState = ^TWorkerPauseState;
  TWorkerPauseState = record
    Data: PRenderExchange;
    Parent: THandle;
  end;
  PRenderPause = ^TRenderPause;
  TPauseCallback = function(P: PRenderPause): Integer; cdecl;
  TRenderPause = record
    Version: Integer;
    NeedToPauseNow: TPauseCallback;
    User: Pointer;
  end;
  TRenderStart = function(Bitmap, Page: Pointer; X, Y, W, H, Rotation,
    Flags: Integer; Pause: PRenderPause): Integer; stdcall;
  TRenderContinue = function(Page: Pointer; Pause: PRenderPause): Integer; stdcall;
  TRenderClose = procedure(Page: Pointer); stdcall;

function PDFDuplicateHandle(SourceProcess, SourceHandle, TargetProcess: THandle;
  var TargetHandle: THandle; DesiredAccess: DWORD; Inherit: BOOL;
  Options: DWORD): BOOL; stdcall; external 'kernel32.dll' name 'DuplicateHandle';
function PDFWaitHandles(Count: DWORD; Handles: Pointer; WaitAll: BOOL;
  Timeout: DWORD): DWORD; stdcall; external 'kernel32.dll' name 'WaitForMultipleObjects';

function ReopenPDFHandle(H: THandle; DesiredAccess, ShareMode,
  Flags: DWORD): THandle; stdcall; external 'kernel32.dll' name 'ReOpenFile';

procedure FPDF_InitLibrary; stdcall; external 'pdfium.dll';
procedure FPDF_DestroyLibrary; stdcall; external 'pdfium.dll';
function FPDF_LoadCustomDocument(Access: Pointer; Password: PAnsiChar): Pointer; stdcall; external 'pdfium.dll';
procedure FPDF_CloseDocument(Doc: Pointer); stdcall; external 'pdfium.dll';
function FPDF_GetPageCount(Doc: Pointer): Integer; stdcall; external 'pdfium.dll';
function FPDF_GetFormType(Doc: Pointer): Integer; stdcall; external 'pdfium.dll';
function FPDF_GetSecurityHandlerRevision(Doc: Pointer): Integer; stdcall; external 'pdfium.dll';
function FPDF_LoadPage(Doc: Pointer; Index: Integer): Pointer; stdcall; external 'pdfium.dll';
procedure FPDF_ClosePage(Page: Pointer); stdcall; external 'pdfium.dll';
function FPDFPage_GetAnnotCount(Page: Pointer): Integer; stdcall; external 'pdfium.dll';
function FPDFPage_GetAnnot(Page: Pointer; Index: Integer): Pointer; stdcall; external 'pdfium.dll';
function FPDFAnnot_GetSubtype(Annot: Pointer): Integer; stdcall; external 'pdfium.dll';
procedure FPDFPage_CloseAnnot(Annot: Pointer); stdcall; external 'pdfium.dll';
function FPDFBitmap_Create(W, H, Alpha: Integer): Pointer; stdcall; external 'pdfium.dll';
procedure FPDFBitmap_Destroy(B: Pointer); stdcall; external 'pdfium.dll';
procedure FPDFBitmap_FillRect(B: Pointer; X, Y, W, H: Integer; Color: Cardinal); stdcall; external 'pdfium.dll';
function FPDFBitmap_GetBuffer(B: Pointer): Pointer; stdcall; external 'pdfium.dll';
function FPDFBitmap_GetStride(B: Pointer): Integer; stdcall; external 'pdfium.dll';

function MapName(const Token: string): string;
begin
  Result := 'Local\FreePDF64.Render.v1.' + Token;
end;

function ValidRegion(AW, AH: Integer; const R: TRect; ALimit: Integer): Boolean;
begin
  Result := (AW > 0) and (AH > 0) and (R.Left >= 0) and (R.Top >= 0) and
    (R.Right <= AW) and (R.Bottom <= AH) and
    (R.Right > R.Left) and (R.Bottom > R.Top) and
    (Int64(R.Right - R.Left) * (R.Bottom - R.Top) <= ALimit div 4);
end;

function PixelAddress(Data: PRenderExchange): NativeUInt;
begin
  Result := NativeUInt(Data) + SizeOf(TRenderExchange);
end;

constructor TPDFRenderProcess.Create(ASource: THandle; AThumbnail: Boolean);
var
  ID: TGUID;
  Token, Name, Cmd, Exe: string;
  SI: TStartupInfo;
  PI: TProcessInformation;
  Source, Remote: THandle;
  ProcessFlags, MapBytes: DWORD;
begin
  inherited Create;
  FPixelLimit := PixelCapacity;
  ProcessFlags := CREATE_NO_WINDOW;
  if AThumbnail then
  begin
    FPixelLimit := ThumbPixelCapacity;
    ProcessFlags := ProcessFlags or BELOW_NORMAL_PRIORITY_CLASS;
  end;
  MapBytes := SizeOf(TRenderExchange) + DWORD(FPixelLimit);
  if CreateGUID(ID) <> 0 then raise Exception.Create('Render-GUID');
  Token := GUIDToString(ID);
  Name := MapName(Token);
  FMap := CreateFileMapping(INVALID_HANDLE_VALUE, nil, PAGE_READWRITE, 0,
    MapBytes, PChar(Name + '.map'));
  if FMap = 0 then RaiseLastOSError;
  if GetLastError = ERROR_ALREADY_EXISTS then raise Exception.Create('Render-Mapping');
  FData := PRenderExchange(MapViewOfFile(FMap, FILE_MAP_ALL_ACCESS, 0, 0, MapBytes));
  if FData = nil then RaiseLastOSError;
  FillChar(FData^, SizeOf(FData^), 0);
  FData^.PixelLimit := FPixelLimit;
  FRequest := CreateEvent(nil, False, False, PChar(Name + '.request'));
  if FRequest = 0 then RaiseLastOSError;
  if GetLastError = ERROR_ALREADY_EXISTS then raise Exception.Create('Render-Request');
  FDone := CreateEvent(nil, False, False, PChar(Name + '.done'));
  if FDone = 0 then RaiseLastOSError;
  if GetLastError = ERROR_ALREADY_EXISTS then raise Exception.Create('Render-Done');

  // Das Originalhandle nicht duplizieren: dessen Dateizeiger wird im UI-Core
  // benutzt. ReOpenFile liefert ein separates Handle auf denselben Dateistand
  // auch nach atomarem Umbenennen/Ersetzen. Keine PDF-Kopie und kein Kennwort.
  Source := ReopenPDFHandle(ASource, GENERIC_READ,
    FILE_SHARE_READ or FILE_SHARE_DELETE, FILE_FLAG_RANDOM_ACCESS);
  if Source = INVALID_HANDLE_VALUE then RaiseLastOSError;
  try
    FillChar(SI, SizeOf(SI), 0);
    SI.cb := SizeOf(SI);
    FillChar(PI, SizeOf(PI), 0);
    Exe := ParamStr(0);
    Cmd := '"' + Exe + '" ' + PDFRenderWorkerSwitch + ' ' + Token + ' ' +
      IntToStr(GetCurrentProcessId);
    UniqueString(Cmd);
    if not CreateProcess(PChar(Exe), PChar(Cmd), nil, nil, False,
      ProcessFlags, nil, nil, SI, PI) then RaiseLastOSError;
    FProcess := PI.hProcess;
    CloseHandle(PI.hThread);
    Remote := 0;
    if not PDFDuplicateHandle(GetCurrentProcess, Source, FProcess, Remote,
      0, False, DUPLICATE_SAME_ACCESS) then RaiseLastOSError;
    FData^.SourceHandle := UInt64(Remote);
  finally
    CloseHandle(Source);
  end;
  FIdleSince := GetTickCount64;
end;

destructor TPDFRenderProcess.Destroy;
begin
  // Kein WaitFor auf dem UI-Thread. Nur den von uns gestarteten isolierten
  // Renderprozess beenden; niemals den Viewer oder fremde Prozesse.
  if FProcess <> 0 then
  begin
    if WaitForSingleObject(FProcess, 0) = WAIT_TIMEOUT then
      TerminateProcess(FProcess, 0);
    CloseHandle(FProcess);
  end;
  if FData <> nil then UnmapViewOfFile(FData);
  if FDone <> 0 then CloseHandle(FDone);
  if FRequest <> 0 then CloseHandle(FRequest);
  if FMap <> 0 then CloseHandle(FMap);
  inherited;
end;

function TPDFRenderProcess.SameRequest(APage, AW, AH, ARotation: Integer;
  const R: TRect): Boolean;
begin
  Result := (FData^.PageIndex = APage) and (FData^.PageWidth = AW) and
    (FData^.PageHeight = AH) and (FData^.Rotation = ARotation) and
    (FData^.Region.Left = R.Left) and (FData^.Region.Top = R.Top) and
    (FData^.Region.Right = R.Right) and (FData^.Region.Bottom = R.Bottom);
end;

procedure TPDFRenderProcess.Cancel;
begin
  if FPending then
  begin
    FAbandoned := True;
    TInterlocked.Exchange(FData^.Cancel, 1);
  end;
end;

procedure TPDFRenderProcess.DiscardCancelled;
begin
  if FPending and FAbandoned and (WaitForSingleObject(FDone, 0) = WAIT_OBJECT_0) then
  begin
    FPending := False;
    FIdleSince := GetTickCount64;
  end;
end;

function TPDFRenderProcess.Expired: Boolean;
begin
  Result := (WaitForSingleObject(FProcess, 0) <> WAIT_TIMEOUT) or
    (not FPending and (GetTickCount64 - FIdleSince >= 5000)) or
    (FPending and FAbandoned and (GetTickCount64 - FStarted >= 30000));
end;

procedure TPDFRenderProcess.ReuseRegion(APage, AW, AH: Integer;
  const AVisible: TRect; var R: TRect);
begin
  if FPending and not FAbandoned and (FData^.PageIndex = APage) and
     (FData^.PageWidth = AW) and (FData^.PageHeight = AH) and (FData^.Rotation = 0) and
     (AVisible.Left >= FData^.Region.Left) and (AVisible.Top >= FData^.Region.Top) and
     (AVisible.Right <= FData^.Region.Right) and (AVisible.Bottom <= FData^.Region.Bottom) then
    R := FData^.Region;
end;

function TPDFRenderProcess.Poll(APage, AW, AH, ARotation: Integer; const R: TRect;
  ABitmap: TBitmap): TPDFRenderPoll;
var
  Y, W, H: Integer;
  Done: DWORD;
begin
  Result := rpFailed;
  if not ValidRegion(AW, AH, R, FPixelLimit) or (ABitmap = nil) then Exit;
  if WaitForSingleObject(FProcess, 0) <> WAIT_TIMEOUT then Exit;
  if FPending then
  begin
    if not SameRequest(APage, AW, AH, ARotation, R) then Cancel;
    Done := WaitForSingleObject(FDone, 0);
    if Done = WAIT_TIMEOUT then
    begin
      if GetTickCount64 - FStarted < 30000 then Result := rpPending;
      Exit;
    end;
    if Done <> WAIT_OBJECT_0 then Exit;
    FPending := False;
    FIdleSince := GetTickCount64;
    if FData^.Status = WorkerFailed then Exit;
    if not FAbandoned and (FData^.Status = WorkerOK) then
    begin
      // Nur ein komplett fertig gerendertes Bild mit exakt gleichem Key.
      W := R.Right - R.Left;
      H := R.Bottom - R.Top;
      ABitmap.PixelFormat := pf32bit;
      ABitmap.SetSize(W, H);
      for Y := 0 to H - 1 do
        Move(PByte(PixelAddress(FData) + NativeUInt(Y) * NativeUInt(W) * 4)^,
          ABitmap.ScanLine[Y]^, W * 4);
      FLastNoNotes := FData^.NoNotes = 1;
      Exit(rpReady);
    end;
  end;
  FAbandoned := False;
  FData^.PageIndex := APage;
  FData^.PageWidth := AW;
  FData^.PageHeight := AH;
  FData^.Rotation := ARotation;
  FData^.Region := R;
  FData^.Status := 0;
  TInterlocked.Exchange(FData^.Cancel, 0);
  FStarted := GetTickCount64;
  FPending := True;
  if SetEvent(FRequest) then Result := rpPending;
end;

function WorkerRead(AContext: Pointer; APosition: Cardinal; ABuffer: Pointer;
  ASize: Cardinal): Integer; cdecl;
var S: THandleStream;
begin
  Result := 0;
  if (AContext = nil) or (ABuffer = nil) or (ASize > Cardinal(MaxInt)) then Exit;
  S := THandleStream(AContext);
  try
    if UInt64(APosition) + ASize > UInt64(S.Size) then Exit;
    S.Position := APosition;
    S.ReadBuffer(PByte(ABuffer)^, Integer(ASize));
    Result := 1;
  except
    Result := 0;
  end;
end;

function WorkerPause(P: PRenderPause): Integer; cdecl;
begin
  Result := Ord((TInterlocked.CompareExchange(
    PWorkerPauseState(P^.User)^.Data^.Cancel, 0, 0) <> 0) or
    (WaitForSingleObject(PWorkerPauseState(P^.User)^.Parent, 0) <> WAIT_TIMEOUT));
end;

function WorkerHasWidgets(Page: Pointer; out NoNotes: Boolean): Boolean;
var I, C, Subtype: Integer; A: Pointer;
begin
  Result := False;
  C := FPDFPage_GetAnnotCount(Page);
  NoNotes := C >= 0;
  for I := 0 to C - 1 do
  begin
    A := FPDFPage_GetAnnot(Page, I);
    if A = nil then
    begin
      NoNotes := False; // Unbekannt nicht als sicher leer behandeln.
      Continue;
    end;
    try
      Subtype := FPDFAnnot_GetSubtype(A);
      if Subtype = 1 then NoNotes := False;
      if Subtype = 20 then Exit(True);
    finally
      FPDFPage_CloseAnnot(A);
    end;
  end;
end;

procedure RunPDFRenderWorker(const AToken: string; AParentPID: Cardinal);
var
  ID: TGUID;
  Name: string;
  M, Req, Done, Parent, Source: THandle;
  Handles: array[0..1] of THandle;
  D: PRenderExchange;
  S: THandleStream;
  Access: TFileAccess;
  Doc, Page, Bmp: Pointer;
  Lib: HMODULE;
  StartRender: TRenderStart;
  ContinueRender: TRenderContinue;
  CloseRender: TRenderClose;
  Pause: TRenderPause;
  PauseState: TWorkerPauseState;
  W, H, Y, Stride, Status, CachedPage, Cap: Integer;
  Buffer: NativeUInt;
  Initialized, NoNotes: Boolean;
begin
  M := 0; Req := 0; Done := 0; Parent := 0; Source := 0;
  D := nil; S := nil; Doc := nil; Page := nil; Bmp := nil;
  Initialized := False;
  SetErrorMode(SEM_FAILCRITICALERRORS or SEM_NOGPFAULTERRORBOX or SEM_NOOPENFILEERRORBOX);
  try
    // Nur die GUID-basierte private IPC akzeptieren, keine Dateipfade.
    ID := StringToGUID(AToken);
    Name := MapName(GUIDToString(ID));
    Parent := OpenProcess(SYNCHRONIZE, False, AParentPID);
    if Parent = 0 then Exit;
    M := OpenFileMapping(FILE_MAP_ALL_ACCESS, False, PChar(Name + '.map'));
    if M = 0 then Exit;
    // Kopf zuerst lesen; beide Prozesse kennen genau zwei erlaubte Groessen.
    D := PRenderExchange(MapViewOfFile(M, FILE_MAP_ALL_ACCESS, 0, 0, SizeOf(TRenderExchange)));
    if D = nil then Exit;
    Cap := D^.PixelLimit;
    UnmapViewOfFile(D);
    D := nil;
    if (Cap <> PixelCapacity) and (Cap <> ThumbPixelCapacity) then Exit;
    D := PRenderExchange(MapViewOfFile(M, FILE_MAP_ALL_ACCESS, 0, 0,
      SizeOf(TRenderExchange) + DWORD(Cap)));
    if D = nil then Exit;
    Req := OpenEvent(SYNCHRONIZE, False, PChar(Name + '.request'));
    Done := OpenEvent(EVENT_MODIFY_STATE, False, PChar(Name + '.done'));
    if (Req = 0) or (Done = 0) then Exit;
    Handles[0] := Parent;
    Handles[1] := Req;
    Lib := GetModuleHandle('pdfium.dll');
    StartRender := TRenderStart(GetProcAddress(Lib, 'FPDF_RenderPageBitmap_Start'));
    ContinueRender := TRenderContinue(GetProcAddress(Lib, 'FPDF_RenderPage_Continue'));
    CloseRender := TRenderClose(GetProcAddress(Lib, 'FPDF_RenderPage_Close'));
    if not Assigned(StartRender) or not Assigned(ContinueRender) or not Assigned(CloseRender) then Exit;
    FPDF_InitLibrary;
    Initialized := True;
    CachedPage := -1;
    NoNotes := False;
    FillChar(Pause, SizeOf(Pause), 0);
    Pause.Version := 1;
    Pause.NeedToPauseNow := WorkerPause;
    PauseState.Data := D;
    PauseState.Parent := Parent;
    Pause.User := @PauseState;
    while PDFWaitHandles(2, @Handles[0], False, 10000) = WAIT_OBJECT_0 + 1 do
    begin
      D^.Status := WorkerFailed;
      D^.NoNotes := 0;
      try
        if Doc = nil then
        begin
          Source := THandle(D^.SourceHandle);
          if (Source = 0) or (Source = INVALID_HANDLE_VALUE) then Break;
          S := THandleStream.Create(Source);
          if (S.Size <= 0) or (S.Size > High(Cardinal)) then Break;
          FillChar(Access, SizeOf(Access), 0);
          Access.FileLen := Cardinal(S.Size);
          Access.GetBlock := WorkerRead;
          Access.Context := S;
          Doc := FPDF_LoadCustomDocument(@Access, nil);
          if Doc = nil then Break;
          if (FPDF_GetFormType(Doc) <> 0) or
             (FPDF_GetSecurityHandlerRevision(Doc) >= 0) then Break;
        end;
        if not ValidRegion(D^.PageWidth, D^.PageHeight, D^.Region, Cap) or
           (D^.PageIndex < 0) or (D^.PageIndex >= FPDF_GetPageCount(Doc)) then Break;
        if WorkerPause(@Pause) <> 0 then
          D^.Status := WorkerCancelled
        else
        begin
          if CachedPage <> D^.PageIndex then
          begin
            if Page <> nil then FPDF_ClosePage(Page);
            Page := FPDF_LoadPage(Doc, D^.PageIndex);
            CachedPage := D^.PageIndex;
            if Page = nil then Break;
            if WorkerHasWidgets(Page, NoNotes) then Break;
          end;
          W := D^.Region.Right - D^.Region.Left;
          H := D^.Region.Bottom - D^.Region.Top;
          Bmp := FPDFBitmap_Create(W, H, 1);
          if Bmp = nil then Break;
          try
            FPDFBitmap_FillRect(Bmp, 0, 0, W, H, $FFFFFFFF);
            try
              Status := StartRender(Bmp, Page, -D^.Region.Left, -D^.Region.Top,
                D^.PageWidth, D^.PageHeight, ((D^.Rotation mod 4) + 4) mod 4,
                $01 or $02 or $0200, @Pause);
              while (Status = 1) and (WorkerPause(@Pause) = 0) do
                Status := ContinueRender(Page, @Pause);
            finally
              CloseRender(Page);
            end;
            if WorkerPause(@Pause) <> 0 then D^.Status := WorkerCancelled
            else if Status = 2 then
            begin
              Buffer := NativeUInt(FPDFBitmap_GetBuffer(Bmp));
              Stride := FPDFBitmap_GetStride(Bmp);
              for Y := 0 to H - 1 do
                Move(PByte(Buffer + NativeUInt(Y) * NativeUInt(Stride))^,
                  PByte(PixelAddress(D) + NativeUInt(Y) * NativeUInt(W) * 4)^, W * 4);
              D^.NoNotes := Ord(NoNotes);
              D^.Status := WorkerOK;
            end;
          finally
            FPDFBitmap_Destroy(Bmp);
            Bmp := nil;
          end;
        end;
      finally
        // Miniaturen behalten keine zuletzt dekodierte native Seite.
        if (Cap = ThumbPixelCapacity) and (Page <> nil) then
        begin
          FPDF_ClosePage(Page);
          Page := nil;
          CachedPage := -1;
        end;
        SetEvent(Done);
      end;
    end;
  finally
    if Bmp <> nil then FPDFBitmap_Destroy(Bmp);
    if Page <> nil then FPDF_ClosePage(Page);
    if Doc <> nil then FPDF_CloseDocument(Doc);
    S.Free;
    if (Source <> 0) and (Source <> INVALID_HANDLE_VALUE) then CloseHandle(Source);
    if Initialized then FPDF_DestroyLibrary;
    if D <> nil then UnmapViewOfFile(D);
    if Done <> 0 then CloseHandle(Done);
    if Req <> 0 then CloseHandle(Req);
    if M <> 0 then CloseHandle(M);
    if Parent <> 0 then CloseHandle(Parent);
  end;
end;

end.
