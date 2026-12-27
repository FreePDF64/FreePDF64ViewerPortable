unit uPDFCompression;

interface

procedure CompressPDFCopy(const Source: string; ExpectedPages: Integer);

implementation

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.IOUtils,
  System.Math, System.Types, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls,
  Vcl.ExtCtrls, Vcl.ComCtrls, Vcl.Dialogs, Vcl.Graphics,
  uPDFLanguage, uPDFModernDialogs;

function L(const DE, EN: string): string;
begin
  if SameText(PDFLanguage, 'en') then Result := EN else Result := DE;
end;

function SizeText(N: Int64): string;
begin
  if N >= Int64(1024)*1024*1024 then
    Result := FormatFloat('0.00', N / (1024.0*1024*1024)) + ' GB'
  else if N >= 1024*1024 then
    Result := FormatFloat('0.00', N / (1024.0*1024)) + ' MB'
  else if N >= 1024 then
    Result := FormatFloat('0.00', N / 1024.0) + ' KB'
  else Result := IntToStr(N) + ' B';
end;

function FileBytes(const Name: string): Int64;
var Stream: TFileStream;
begin
  Stream := TFileStream.Create(Name, fmOpenRead or fmShareDenyNone);
  try Result := Stream.Size; finally Stream.Free; end;
end;

function QuotePath(const Name: string): string;
begin
  // Nur vollstaendige Dateipfade, niemals eine Shell-Kommandozeile.
  if (Pos('"', Name) <> 0) or (Pos(#0, Name) <> 0) then
    raise Exception.Create(L('Ungültiger Dateiname.', 'Invalid filename.'));
  Result := '"' + Name + '"';
end;

type
  TCompressionDialog = class(TForm)
  private
    FExe, FSource, FTemp, FLog, FOptions, FError: string;
    FProcess: THandle;
    FPhase, FExpectedPages: Integer;
    FCancelled, FCompleted: Boolean;
    FTimer: TTimer;
    FLabel: TLabel;
    FCancel: TButton;
    procedure StartProcess(const Args: string);
    procedure StopProcess;
    procedure TimerTick(Sender: TObject);
    procedure RequestCancel(Sender: TObject);
    procedure QueryClose(Sender: TObject; var CanClose: Boolean);
    function ErrorDetails(Code: DWORD): string;
  public
    constructor CreateJob(const Exe, Source, Temp, Log, Options: string; ExpectedPages: Integer);
    destructor Destroy; override;
    function Execute: Boolean;
    property Error: string read FError;
  end;

constructor TCompressionDialog.CreateJob(const Exe, Source, Temp, Log, Options: string; ExpectedPages: Integer);
var PPI: Integer; Bar: TProgressBar;
  function Sc(N: Integer): Integer;
  begin Result := MulDiv(N, PPI, 96); end;
begin
  inherited CreateNew(nil);
  FExe := Exe; FSource := Source; FTemp := Temp; FLog := Log; FOptions := Options;
  FExpectedPages := ExpectedPages;
  PPI := Screen.PixelsPerInch;
  if Assigned(Screen.ActiveForm) then PPI := Screen.ActiveForm.CurrentPPI;
  PPI := Max(96, PPI);
  Scaled := False; PixelsPerInch := PPI;
  Font.Name := 'Segoe UI'; Font.Size := 9;
  Caption := L('PDF-Dateigröße reduzieren', 'Reduce PDF file size');
  BorderStyle := bsDialog; Position := poMainFormCenter;
  ClientWidth := Sc(440); ClientHeight := Sc(142);
  FLabel := TLabel.Create(Self); FLabel.Parent := Self;
  FLabel.AutoSize := False; FLabel.WordWrap := True;
  FLabel.SetBounds(Sc(14), Sc(12), Sc(412), Sc(46));
  FLabel.Caption := L('PDF wird komprimiert. Bitte warten ...', 'Compressing PDF. Please wait ...');
  Bar := TProgressBar.Create(Self); Bar.Parent := Self;
  Bar.SetBounds(Sc(14), Sc(62), Sc(412), Sc(20));
  Bar.Style := pbstMarquee; Bar.MarqueeInterval := 35;
  FCancel := TButton.Create(Self); FCancel.Parent := Self;
  FCancel.Caption := L('Abbrechen', 'Cancel'); FCancel.Cancel := True;
  FCancel.SetBounds(Sc(314), Sc(99), Sc(112), Sc(29));
  FCancel.OnClick := RequestCancel;
  OnCloseQuery := QueryClose;
  FTimer := TTimer.Create(Self); FTimer.Enabled := False;
  FTimer.Interval := 100; FTimer.OnTimer := TimerTick;
end;

procedure TCompressionDialog.StartProcess(const Args: string);
var SA: TSecurityAttributes; SI: TStartupInfo; PI: TProcessInformation;
  LogHandle, NullHandle: THandle; Cmd: string;
begin
  ZeroMemory(@SA, SizeOf(SA)); SA.nLength := SizeOf(SA); SA.bInheritHandle := True;
  LogHandle := CreateFile(PChar(FLog), GENERIC_WRITE, FILE_SHARE_READ,
    @SA, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, 0);
  if LogHandle = INVALID_HANDLE_VALUE then RaiseLastOSError;
  try
    NullHandle := CreateFile('NUL', GENERIC_READ, FILE_SHARE_READ or FILE_SHARE_WRITE,
      @SA, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, 0);
    if NullHandle = INVALID_HANDLE_VALUE then RaiseLastOSError;
    try
      ZeroMemory(@SI, SizeOf(SI)); SI.cb := SizeOf(SI);
      SI.dwFlags := STARTF_USESTDHANDLES;
      SI.hStdInput := NullHandle; SI.hStdOutput := LogHandle; SI.hStdError := LogHandle;
      Cmd := QuotePath(FExe) + ' ' + Args; UniqueString(Cmd);
      if not CreateProcess(PChar(FExe), PChar(Cmd), nil, nil, True,
        CREATE_NO_WINDOW, nil, nil, SI, PI) then RaiseLastOSError;
      FProcess := PI.hProcess;
      CloseHandle(PI.hThread);
    finally CloseHandle(NullHandle); end;
  finally CloseHandle(LogHandle); end;
end;

procedure TCompressionDialog.StopProcess;
begin
  if FProcess = 0 then Exit;
  if WaitForSingleObject(FProcess, 0) = WAIT_TIMEOUT then
  begin
    TerminateProcess(FProcess, 1);
    WaitForSingleObject(FProcess, INFINITE);
  end;
  CloseHandle(FProcess); FProcess := 0;
end;

destructor TCompressionDialog.Destroy;
begin
  if Assigned(FTimer) then FTimer.Enabled := False;
  StopProcess;
  inherited;
end;

procedure TCompressionDialog.RequestCancel(Sender: TObject);
begin
  if FCompleted or FCancelled then Exit;
  FCancelled := True; FCancel.Enabled := False;
  FLabel.Caption := L('Verarbeitung wird abgebrochen ...', 'Cancelling ...');
  if (FProcess <> 0) and (WaitForSingleObject(FProcess, 0) = WAIT_TIMEOUT) then
    if not TerminateProcess(FProcess, 1) then
      FLabel.Caption := L('Warte auf Prozessende ...', 'Waiting for process to exit ...');
end;

procedure TCompressionDialog.QueryClose(Sender: TObject; var CanClose: Boolean);
begin
  CanClose := FCompleted;
  if not CanClose then RequestCancel(Sender);
end;

function TCompressionDialog.ErrorDetails(Code: DWORD): string;
var S: TFileStream; Bytes: TBytes; N: Integer;
begin
  Result := L('QPDF meldet einen Fehler oder eine Warnung (Code ',
    'QPDF reported an error or warning (code ') + IntToStr(Code) + ').';
  try
    S := TFileStream.Create(FLog, fmOpenRead or fmShareDenyNone);
    try
      N := Integer(Min(S.Size, Int64(8192)));
      SetLength(Bytes, N);
      if N > 0 then
      begin
        S.ReadBuffer(Bytes[0], N);
        Result := Result + sLineBreak + Trim(TEncoding.UTF8.GetString(Bytes));
      end;
    finally S.Free; end;
  except
    // Der Exit-Code bleibt auch bei nicht lesbarer Diagnose erhalten.
  end;
end;

procedure TCompressionDialog.TimerTick(Sender: TObject);
var Code, Status: DWORD;
  Pages: Integer;
  S: TFileStream;
  Data: TBytes;
begin
  FTimer.Enabled := False;
  try
    try
      Status := WaitForSingleObject(FProcess, 0);
      if Status = WAIT_TIMEOUT then Exit;
      if Status <> WAIT_OBJECT_0 then RaiseLastOSError;
      if not GetExitCodeProcess(FProcess, Code) then RaiseLastOSError;
      CloseHandle(FProcess); FProcess := 0;
      if FCancelled then begin FCompleted := True; ModalResult := mrCancel; Exit; end;
      // Auch qpdf-Code 3 (Warnungen) nicht als ungeprueften Erfolg akzeptieren.
      if Code <> 0 then raise Exception.Create(ErrorDetails(Code));
      if FPhase = 0 then
      begin
        FPhase := 1;
        FLabel.Caption := L('Komprimierte PDF wird geprüft ...', 'Checking compressed PDF ...');
        StartProcess('--check ' + QuotePath(FTemp));
        Exit;
      end;
      if FPhase = 1 then
      begin
        FPhase := 2;
        FLabel.Caption := L('Seitenanzahl wird geprüft ...', 'Checking page count ...');
        StartProcess('--show-npages ' + QuotePath(FTemp));
        Exit;
      end;
      S := TFileStream.Create(FLog, fmOpenRead or fmShareDenyNone);
      try
        if (S.Size <= 0) or (S.Size > 128) then
          raise Exception.Create(L('Seitenanzahl konnte nicht geprüft werden.', 'Could not verify page count.'));
        SetLength(Data, Integer(S.Size));
        S.ReadBuffer(Data[0], Length(Data));
        if not TryStrToInt(Trim(TEncoding.UTF8.GetString(Data)), Pages) or (Pages <> FExpectedPages) then
          raise Exception.Create(L('Seitenanzahl stimmt nicht überein.', 'Page count does not match.'));
      finally S.Free; end;
      FCompleted := True; ModalResult := mrOk;
    except
      on E: Exception do
      begin FError := E.Message; FCompleted := True; ModalResult := mrAbort; end;
    end;
  finally
    FTimer.Enabled := not FCompleted;
  end;
end;

function TCompressionDialog.Execute: Boolean;
begin
  StartProcess(QuotePath(FSource) + ' ' + FOptions + ' ' + QuotePath(FTemp));
  FTimer.Enabled := True;
  try
    Result := ShowModal = mrOk;
  finally
    FTimer.Enabled := False;
    StopProcess;
  end;
end;

procedure CompressPDFCopy(const Source: string; ExpectedPages: Integer);
var F: TForm; R: TRadioGroup; A: TLabel; B: TButton;
  D: TSaveDialog; J: TCompressionDialog;
  Exe, Dest, Input, Temp, Log, WorkDir, Options, Report: string;
  BeforeSize, AfterSize: Int64;
  SourceHandle: THandle;
  PPI, Mode: Integer;
  function Sc(N: Integer): Integer;
  begin Result := MulDiv(N, PPI, 96); end;
  procedure Info(const Msg: string; Kind: TMsgDlgType);
  begin PDFModernMessageDlg(Msg, Kind, [mbOK], 0); end;
begin
  Exe := IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0))) + 'qpdf\qpdf.exe';
  if not FileExists(Exe) then
  begin Info(L('qpdf\qpdf.exe fehlt.', 'qpdf\qpdf.exe is missing.'), mtError); Exit; end;
  Input := ExpandFileName(Source);
  try
    BeforeSize := FileBytes(Input);
    F := TForm.CreateNew(nil);
    try
      PPI := Screen.PixelsPerInch;
      if Assigned(Screen.ActiveForm) then PPI := Screen.ActiveForm.CurrentPPI;
      PPI := Max(96, PPI);
      F.Scaled := False; F.PixelsPerInch := PPI;
      F.Font.Name := 'Segoe UI'; F.Font.Size := 9;
      F.Caption := L('PDF-Dateigröße reduzieren', 'Reduce PDF file size');
      F.Position := poMainFormCenter; F.BorderStyle := bsDialog;
      F.ClientWidth := Sc(480); F.ClientHeight := Sc(288);
      A := TLabel.Create(F); A.Parent := F; A.AutoSize := False;
      A.Caption := L('Ursprüngliche Dateigröße: ', 'Original file size: ') + SizeText(BeforeSize);
      A.SetBounds(Sc(14), Sc(13), Sc(452), Sc(23));
      R := TRadioGroup.Create(F); R.Parent := F;
      R.Caption := L('Komprimierung', 'Compression');
      R.SetBounds(Sc(14), Sc(43), Sc(452), Sc(105));
      R.Items.Add(L('Verlustfrei (empfohlen)', 'Lossless (recommended)'));
      R.Items.Add(L('Ausgewogen – JPEG-Qualität 85', 'Balanced – JPEG quality 85'));
      R.Items.Add(L('Stark – JPEG-Qualität 65', 'Strong – JPEG quality 65'));
      R.ItemIndex := 0;
      A := TLabel.Create(F); A.Parent := F; A.AutoSize := False; A.WordWrap := True;
      A.SetBounds(Sc(14), Sc(159), Sc(452), Sc(76));
      A.Caption := L('Das Original bleibt unverändert. JPEG-Komprimierung kann Bildqualität kosten. '+
        'PDF/A- und PDF/X-Konformität ist nach dem Umschreiben nicht garantiert.',
        'The original remains unchanged. JPEG compression may reduce image quality. '+
        'PDF/A and PDF/X conformance is not guaranteed after rewriting.');
      B := TButton.Create(F); B.Parent := F; B.Default := True; B.ModalResult := mrOk;
      B.Caption := L('Speichern ...', 'Save ...'); B.SetBounds(Sc(224), Sc(244), Sc(115), Sc(29));
      B := TButton.Create(F); B.Parent := F; B.Cancel := True; B.ModalResult := mrCancel;
      B.Caption := L('Abbrechen', 'Cancel'); B.SetBounds(Sc(351), Sc(244), Sc(115), Sc(29));
      if F.ShowModal <> mrOk then Exit;
      Mode := R.ItemIndex;
    finally F.Free; end;

    D := TSaveDialog.Create(nil);
    try
      D.Title := L('Komprimierte PDF speichern', 'Save compressed PDF');
      D.Filter := 'PDF (*.pdf)|*.pdf'; D.DefaultExt := 'pdf';
      D.Options := D.Options + [ofPathMustExist, ofNoReadOnlyReturn];
      D.InitialDir := ExtractFilePath(Input);
      D.FileName := ChangeFileExt(ExtractFileName(Input), '') + L('_komprimiert.pdf', '_compressed.pdf');
      if not D.Execute then Exit;
      Dest := ExpandFileName(D.FileName);
    finally D.Free; end;
    if SameText(Dest, Input) or FileExists(Dest) or DirectoryExists(Dest) then
    begin Info(L('Bitte einen neuen, noch nicht vorhandenen Dateinamen wählen.',
      'Choose a new filename that does not already exist.'), mtWarning); Exit; end;

    // Original gegen gleichzeitiges Schreiben/Loeschen sichern. QPDF darf lesen.
    SourceHandle := CreateFile(PChar(Input), GENERIC_READ, FILE_SHARE_READ,
      nil, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, 0);
    if SourceHandle = INVALID_HANDLE_VALUE then RaiseLastOSError;
    try
      BeforeSize := FileBytes(Input);
      WorkDir := TPath.Combine(ExtractFileDir(Dest), '.fp64-compress-' + TGUID.NewGuid.ToString);
      if not CreateDir(WorkDir) then RaiseLastOSError;
      Temp := TPath.Combine(WorkDir, 'output.pdf'); Log := TPath.Combine(WorkDir, 'qpdf.log');
      try
        Options := '--compress-streams=y --recompress-flate --compression-level=9 --object-streams=generate';
        case Mode of
          1: Options := Options + ' --optimize-images --jpeg-quality=85';
          2: Options := Options + ' --optimize-images --jpeg-quality=65';
        end;
        J := TCompressionDialog.CreateJob(Exe, Input, Temp, Log, Options, ExpectedPages);
        try
          if not J.Execute then
          begin
            if J.Error <> '' then Info(J.Error, mtError);
            Exit;
          end;
        finally J.Free; end;
        AfterSize := FileBytes(Temp);
        if (AfterSize <= 0) then raise Exception.Create(L('Leere Ergebnisdatei.', 'Empty output file.'));
        if AfterSize >= BeforeSize then
        begin
          Info(L('Keine Größenreduzierung erzielt. Es wurde keine neue PDF gespeichert.',
            'No size reduction achieved. No new PDF was saved.') + sLineBreak +
            L('Original: ', 'Original: ') + SizeText(BeforeSize) + sLineBreak +
            L('Ergebnis: ', 'Result: ') + SizeText(AfterSize), mtInformation);
          Exit;
        end;
        // Atomare Umbenennung auf demselben Laufwerk, niemals REPLACE_EXISTING.
        if not MoveFileEx(PChar(Temp), PChar(Dest), MOVEFILE_WRITE_THROUGH) then RaiseLastOSError;
        Report := L('Komprimierte PDF gespeichert.', 'Compressed PDF saved.') + sLineBreak + sLineBreak +
          L('Original: ', 'Original: ') + SizeText(BeforeSize) + sLineBreak +
          L('Ergebnis: ', 'Result: ') + SizeText(AfterSize) + sLineBreak +
          L('Ersparnis: ', 'Saved: ') + SizeText(BeforeSize - AfterSize) + ' (' +
          FormatFloat('0.0', 100.0 * (BeforeSize - AfterSize) / BeforeSize) + ' %)' +
          sLineBreak + sLineBreak + Dest;
        Info(Report, mtInformation);
      finally
        System.SysUtils.DeleteFile(Temp);
        System.SysUtils.DeleteFile(Log);
        RemoveDir(WorkDir);
      end;
    finally CloseHandle(SourceHandle); end;
  except
    on E: Exception do Info(L('Komprimierung fehlgeschlagen: ', 'Compression failed: ') + E.Message, mtError);
  end;
end;

end.
