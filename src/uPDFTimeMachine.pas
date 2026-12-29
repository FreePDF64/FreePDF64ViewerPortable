unit uPDFTimeMachine;

interface

uses
  System.SysUtils, Vcl.Forms;

type
  TPDFHistoryEntry = record
    FileName: string;
    Page, Zoom, X, Y, ViewMode: Integer;
    TwoPage, Continuous, Pinned, Encrypted: Boolean;
    Visited: TDateTime;
  end;

var
  PDFHistoryEnabled: Boolean = False;
  PDFHistoryIncludeProtected: Boolean = False;
  PDFHistoryGeneration: Cardinal = 0;

procedure InitializePDFHistory;
procedure RememberPDFHistory(const Entry: TPDFHistoryEntry);
function SavePDFHistory: Boolean;
function ShowPDFTimeMachine(AOwner: TForm; out Entry: TPDFHistoryEntry): Boolean;

implementation

uses
  Winapi.Windows, Winapi.Messages, Winapi.CommCtrl, Winapi.RichEdit, System.Classes, System.IniFiles, System.DateUtils, System.Types,
  System.Generics.Collections, System.Math, Vcl.Controls, Vcl.StdCtrls,
  Vcl.ExtCtrls, Vcl.ComCtrls, Vcl.Graphics, Vcl.Dialogs,
  uPDFPortablePaths, uPDFLanguage, uPDFModernDialogs, uFreePDF64PDFiumCore;

const
  MaxHistory = 3000;
  HistoryColumnKeys: array[0..4] of string = ('DateColumnWidth96',
    'FileColumnWidth96', 'PageColumnWidth96', 'ZoomColumnWidth96', 'PinnedColumnWidth96');
  HistoryColumnDefaults: array[0..4] of Integer = (130, 210, 60, 62, 88);

var
  HistoryDays: Integer = 30;
  Entries, Pending: TList<TPDFHistoryEntry>;
  HistoryLoaded, HistoryDirty: Boolean;
  LastDialogWidth96, LastDialogHeight96: Integer;
  LastHelpWidth96, LastHelpHeight96: Integer;
  LastColumnWidths96: array[0..4] of Integer;
  LastColumnWidthsAvailable: Boolean;

function HistoryPath: string;
begin
  Result := ViewerDataFolder + 'PDFTimeMachine.ini';
end;

procedure InitializePDFHistory;
var
  Ini: TIniFile;
begin
  try
    Ini := TIniFile.Create(ViewerIniFileName);
    try
      PDFHistoryEnabled := Ini.ReadBool('PDFTimeMachine', 'Enabled', True);
      PDFHistoryIncludeProtected := Ini.ReadBool('PDFTimeMachine', 'IncludeProtected', False);
      HistoryDays := Ini.ReadInteger('PDFTimeMachine', 'Days', 30);
      if not (HistoryDays in [7, 30, 90]) then HistoryDays := 30;
    finally
      Ini.Free;
    end;
  except
    PDFHistoryEnabled := False;
    PDFHistoryIncludeProtected := False;
  end;
end;

procedure TrimHistory(AList: TList<TPDFHistoryEntry>);
var
  I: Integer;
  Limit: TDateTime;
begin
  Limit := Now - HistoryDays;
  for I := AList.Count - 1 downto 0 do
    if not AList[I].Pinned and (AList[I].Visited < Limit) then
      AList.Delete(I);
  while AList.Count > MaxHistory do
  begin
    I := AList.Count - 1;
    while (I >= 0) and AList[I].Pinned do Dec(I);
    if I < 0 then Break;
    AList.Delete(I);
  end;
end;

procedure InsertVisit(AList: TList<TPDFHistoryEntry>; const Entry: TPDFHistoryEntry);
var
  E: TPDFHistoryEntry;
begin
  E := Entry;
  if AList.Count > 0 then
    if SameText(AList[0].FileName, E.FileName) and
       (AList[0].Page = E.Page) and not AList[0].Pinned and
       (Abs(E.Visited - AList[0].Visited) < 5 / 1440) then
    begin
      AList[0] := E;
      Exit;
    end;
  AList.Insert(0, E);
  if AList.Count > MaxHistory then TrimHistory(AList);
end;

// Aufruf aus der PDF-Ansicht: weder Dateioperationen noch PDFium-Zugriffe.
procedure RememberPDFHistory(const Entry: TPDFHistoryEntry);
begin
  if not PDFHistoryEnabled or
     (Entry.Encrypted and not PDFHistoryIncludeProtected) then Exit;
  if HistoryLoaded then InsertVisit(Entries, Entry)
  else
  begin
    if Pending = nil then Pending := TList<TPDFHistoryEntry>.Create;
    InsertVisit(Pending, Entry);
  end;
  HistoryDirty := True;
end;

procedure LoadHistory;
var
  Ini: TMemIniFile;
  I, N: Integer;
  Section: string;
  E: TPDFHistoryEntry;
  Stamp: Int64;
begin
  if HistoryLoaded then Exit;
  Entries := TList<TPDFHistoryEntry>.Create;
  try
    Ini := TMemIniFile.Create(HistoryPath, TEncoding.UTF8);
    try
      N := EnsureRange(Ini.ReadInteger('History', 'Count', 0), 0, MaxHistory);
      for I := 0 to N - 1 do
      begin
        Section := 'Entry' + IntToStr(I);
        E := Default(TPDFHistoryEntry);
        E.FileName := Ini.ReadString(Section, 'File', '');
        E.Page := Ini.ReadInteger(Section, 'Page', -1);
        E.Zoom := Ini.ReadInteger(Section, 'Zoom', 10000);
        E.X := EnsureRange(Ini.ReadInteger(Section, 'X', 0), -2000000, 2000000);
        E.Y := EnsureRange(Ini.ReadInteger(Section, 'Y', 0), -2000000, 2000000);
        E.ViewMode := EnsureRange(Ini.ReadInteger(Section, 'ViewMode', 3), 0, 4);
        E.TwoPage := Ini.ReadBool(Section, 'TwoPage', False);
        E.Continuous := Ini.ReadBool(Section, 'Continuous', True);
        E.Pinned := Ini.ReadBool(Section, 'Pinned', False);
        E.Encrypted := Ini.ReadBool(Section, 'Encrypted', False);
        Stamp := StrToInt64Def(Ini.ReadString(Section, 'Visited', '0'), 0);
        if (E.FileName = '') or not SameText(ExtractFileExt(E.FileName), '.pdf') or
           (E.Page < 0) or (E.Page > 100000000) or (E.Zoom < 800) or (E.Zoom > 640000) or
           (Stamp < 1) or (Stamp > DateTimeToUnix(Now + 1, False)) then Continue;
        E.Visited := UnixToDateTime(Stamp, False);
        Entries.Add(E);
      end;
    finally
      Ini.Free;
    end;
    if Pending <> nil then
      for I := Pending.Count - 1 downto 0 do InsertVisit(Entries, Pending[I]);
    FreeAndNil(Pending);
    N := Entries.Count;
    TrimHistory(Entries);
    if N <> Entries.Count then HistoryDirty := True;
    HistoryLoaded := True;
  except
    FreeAndNil(Entries);
    raise;
  end;
end;

function SavePDFHistory: Boolean;
var
  Ini: TMemIniFile;
  I: Integer;
  E: TPDFHistoryEntry;
  Section, Path, Temp: string;
begin
  Result := False;
  if not HistoryDirty then Exit(True);
  Temp := '';
  try
    LoadHistory;
    TrimHistory(Entries);
    Path := HistoryPath;
    Temp := Path + '.tmp';
    Ini := TMemIniFile.Create(Temp, TEncoding.UTF8);
    try
      Ini.Clear;
      Ini.WriteInteger('History', 'Count', Entries.Count);
      for I := 0 to Entries.Count - 1 do
      begin
        E := Entries[I];
        Section := 'Entry' + IntToStr(I);
        Ini.WriteString(Section, 'File', E.FileName);
        Ini.WriteInteger(Section, 'Page', E.Page);
        Ini.WriteInteger(Section, 'Zoom', E.Zoom);
        Ini.WriteInteger(Section, 'X', E.X);
        Ini.WriteInteger(Section, 'Y', E.Y);
        Ini.WriteInteger(Section, 'ViewMode', E.ViewMode);
        Ini.WriteBool(Section, 'TwoPage', E.TwoPage);
        Ini.WriteBool(Section, 'Continuous', E.Continuous);
        Ini.WriteBool(Section, 'Pinned', E.Pinned);
        Ini.WriteBool(Section, 'Encrypted', E.Encrypted);
        Ini.WriteString(Section, 'Visited', IntToStr(DateTimeToUnix(E.Visited, False)));
      end;
      Ini.UpdateFile;
    finally
      Ini.Free;
    end;
    if not MoveFileEx(PChar(Temp), PChar(Path),
      MOVEFILE_REPLACE_EXISTING or MOVEFILE_WRITE_THROUGH) then RaiseLastOSError;
    HistoryDirty := False;
    Result := True;
  except
    if Temp <> '' then System.SysUtils.DeleteFile(Temp);
  end;
end;

type
  TPDFTimeMachineHelpForm = class(TForm)
  private
    FScroll: TScrollBox;
    FContent: TPanel;
    FContentsPanel: TPanel;
    FContentsTitle: TLabel;
    FContentsLinks: array[0..11] of TLabel;
    FChapterCards, FCards: array[0..11] of TPanel;
    FHeads, FBodies: array[0..11] of TLabel;
    FCount, FDpi: Integer;
    FLayoutBusy: Boolean;
    FSearchEdit: TEdit;
    FSearchIndex: Integer;
    FHighlight: TRichEdit;
    FHighlightLabel: TLabel;
    function Px(Value: Integer): Integer;
    procedure AddSection(const ATitle, ABody: string);
    procedure BuildContents;
    procedure JumpToSection(Sender: TObject);
    procedure LayoutCards(Sender: TObject);
    procedure SaveWindowSize;
    procedure FindNextHelp(Sender: TObject);
    procedure FindHelp(Sender: TObject; Backward: Boolean);
    procedure CMDialogKey(var Message: TCMDialogKey); message CM_DIALOGKEY;
  protected
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
    function DoMouseWheel(Shift: TShiftState; WheelDelta: Integer;
      MousePos: TPoint): Boolean; override;
  public
    constructor CreateForViewer(AOwner: TForm; ADpi: Integer);
  end;

  TPDFTimeMachineForm = class(TForm)
  private
    FSearch: TEdit;
    FFilter, FRetention: TComboBox;
    FFilterLabel, FRetentionLabel: TLabel;
    FPrivate, FIncludeProtected: TCheckBox;
    FList: TListView;
    FPreview: TImage;
    FPath, FStatus: TLabel;
    FOpen, FPin, FDelete, FPreviewButton: TButton;
    FEntry: TPDFHistoryEntry;
    FLayoutDpi: Integer;
    function SelectedIndex: Integer;
    procedure RefreshList(Sender: TObject);
    procedure SelectionChanged(Sender: TObject; Item: TListItem; Selected: Boolean);
    procedure OpenClick(Sender: TObject);
    procedure PinClick(Sender: TObject);
    procedure DeleteClick(Sender: TObject);
    procedure ClearClick(Sender: TObject);
    procedure PrivateClick(Sender: TObject);
    procedure IncludeProtectedClick(Sender: TObject);
    procedure RetentionChanged(Sender: TObject);
    procedure PreviewClick(Sender: TObject);
    procedure SaveChanges;
    procedure LoadColumnWidths;
    procedure SaveWindowSize;
    procedure DialogClose(Sender: TObject; var Action: TCloseAction);
    procedure AlignFilterLabels(Sender: TObject);
    procedure HelpClick(Sender: TObject);
    procedure DialogKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure UpdateHistoryStatus;
  public
    constructor CreateForViewer(AOwner: TForm);
  end;

constructor TPDFTimeMachineForm.CreateForViewer(AOwner: TForm);
var
  Dpi, W, H, M, B, Y, Side: Integer;
  Width96, Height96: Integer;
  Ini: TIniFile;
  Btn: TButton;
  C: TListColumn;
  function S(V: Integer): Integer;
  begin
    Result := MulDiv(V, Dpi, 96);
  end;
  function MakeButton(const CaptionText: string; X, AY, Width: Integer;
    Click: TNotifyEvent): TButton;
  begin
    Result := TButton.Create(Self);
    Result.Parent := Self;
    Result.Caption := Tr(CaptionText);
    Result.SetBounds(X, AY, Width, B);
    Result.Anchors := [akLeft, akBottom];
    Result.OnClick := Click;
  end;
begin
  inherited CreateNew(AOwner);
  Dpi := Max(96, AOwner.CurrentPPI);
  FLayoutDpi := Dpi;
  Scaled := False;
  PixelsPerInch := Dpi;
  OnClose := DialogClose;
  KeyPreview := True;
  OnKeyDown := DialogKeyDown;
  Caption := Tr('PDF-Zeitmaschine');
  Position := poOwnerFormCenter;
  BorderStyle := bsSizeable;
  Font.Assign(AOwner.Font);
  M := S(12);
  B := S(30);
  // Clientgroesse in 96-DPI-Einheiten speichern, damit ein Monitorwechsel
  // die Dialoggroesse nicht ungewollt verdoppelt oder verkleinert.
  Width96 := 900;
  Height96 := 530;
  try
    Ini := TIniFile.Create(ViewerIniFileName);
    try
      Width96 := Ini.ReadInteger('PDFTimeMachine', 'WindowWidth96', 900);
      Height96 := Ini.ReadInteger('PDFTimeMachine', 'WindowHeight96', 530);
    finally
      Ini.Free;
    end;
  except
    Width96 := 900;
    Height96 := 530;
  end;
  // Im laufenden Programm auch auf schreibgeschuetzten Datentraegern
  // die letzte Groesse beibehalten.
  if LastDialogWidth96 > 0 then Width96 := LastDialogWidth96;
  if LastDialogHeight96 > 0 then Height96 := LastDialogHeight96;
  if (Width96 < 640) or (Width96 > 12000) then Width96 := 900;
  if (Height96 < 360) or (Height96 > 12000) then Height96 := 530;
  W := Min(S(Width96), Screen.MonitorFromWindow(AOwner.Handle).WorkareaRect.Width - S(40));
  H := Min(S(Height96), Screen.MonitorFromWindow(AOwner.Handle).WorkareaRect.Height - S(60));
  ClientWidth := W;
  ClientHeight := H;
  Constraints.MinWidth := Min(Width, S(680));
  Constraints.MinHeight := Min(Height, S(400));
  Side := S(182);

  FFilterLabel := TLabel.Create(Self);
  FFilterLabel.Parent := Self;
  FFilterLabel.AutoSize := True;
  FFilterLabel.Caption := Tr('Zeitfilter:');
  FFilterLabel.Left := W-M-S(180)-S(8)-FFilterLabel.Width;
  FFilterLabel.Top := M;
  FFilterLabel.Anchors := [akTop, akRight];

  FSearch := TEdit.Create(Self);
  FSearch.Parent := Self;
  FSearch.SetBounds(M, M, FFilterLabel.Left-2*M, S(26));
  FSearch.TextHint := Tr('Dateiname, Pfad oder Seite suchen...');
  FSearch.Anchors := [akLeft, akTop, akRight];
  FFilter := TComboBox.Create(Self);
  FFilter.Parent := Self;
  FFilter.Style := csDropDownList;
  FFilter.SetBounds(W-M-S(180), M, S(180), S(26));
  FFilter.Anchors := [akTop, akRight];
  FFilterLabel.FocusControl := FFilter;
  FFilter.Items.Add(Tr('Alle Einträge'));
  FFilter.Items.Add(Tr('Heute'));
  FFilter.Items.Add(Tr('Gestern'));
  FFilter.Items.Add(Tr('Letzte 7 Tage'));
  FFilter.Items.Add(Tr('Letzte 30 Tage'));
  FFilter.Items.Add(Tr('Angeheftet'));
  FFilter.ItemIndex := 0;
  FFilter.OnChange := RefreshList;
  FSearch.OnChange := RefreshList;

  FPrivate := TCheckBox.Create(Self);
  FPrivate.Parent := Self;
  FPrivate.Caption := Tr('Privater Lesemodus (Verlauf pausieren)');
  FPrivate.SetBounds(M, M + S(34), W-3*M-S(205), S(22));
  FPrivate.Anchors := [akLeft, akTop, akRight];
  FPrivate.Checked := not PDFHistoryEnabled;
  FPrivate.OnClick := PrivateClick;
  FRetentionLabel := TLabel.Create(Self);
  FRetentionLabel.Parent := Self;
  FRetentionLabel.AutoSize := True;
  FRetentionLabel.Caption := Tr('Aufbewahrung:');
  FRetentionLabel.Left := W-M-S(94)-S(8)-FRetentionLabel.Width;
  FRetentionLabel.Top := M+S(32);
  FRetentionLabel.Anchors := [akTop, akRight];
  FRetention := TComboBox.Create(Self);
  FRetention.Parent := Self;
  FRetention.Style := csDropDownList;
  FRetention.SetBounds(W-M-S(94), M+S(32), S(94), S(26));
  FRetention.Anchors := [akTop, akRight];
  FRetentionLabel.FocusControl := FRetention;
  FRetention.Items.Add(Tr('7 Tage'));
  FRetention.Items.Add(Tr('30 Tage'));
  FRetention.Items.Add(Tr('90 Tage'));
  case HistoryDays of
    7: FRetention.ItemIndex := 0;
    90: FRetention.ItemIndex := 2;
  else FRetention.ItemIndex := 1;
  end;
  FRetention.OnChange := RetentionChanged;

  FIncludeProtected := TCheckBox.Create(Self);
  FIncludeProtected.Parent := Self;
  FIncludeProtected.Caption := Tr('Geschützte PDFs im Verlauf erfassen');
  FIncludeProtected.SetBounds(M, M + S(64), W-2*M, S(22));
  FIncludeProtected.Anchors := [akLeft, akTop, akRight];
  FIncludeProtected.Checked := PDFHistoryIncludeProtected;
  FIncludeProtected.Hint := Tr('Speichert Lesepositionen und Dateipfade, aber keine Kennwörter oder Seitenvorschauen.');
  FIncludeProtected.ShowHint := True;
  FIncludeProtected.OnClick := IncludeProtectedClick;

  Y := M + S(96);
  FList := TListView.Create(Self);
  FList.Parent := Self;
  FList.SetBounds(M, Y, W-Side-3*M, H-Y- S(104));
  FList.Anchors := [akLeft, akTop, akRight, akBottom];
  FList.ViewStyle := vsReport;
  FList.ReadOnly := True;
  FList.RowSelect := True;
  FList.HideSelection := False;
  C := FList.Columns.Add; C.Caption := Tr('Datum / Uhrzeit'); C.Width := S(130);
  C := FList.Columns.Add; C.Caption := Tr('Dateiname'); C.Width := S(210);
  C := FList.Columns.Add; C.Caption := Tr('Seite'); C.Width := S(60);
  C := FList.Columns.Add; C.Caption := 'Zoom'; C.Width := S(62);
  C := FList.Columns.Add; C.Caption := Tr('Angeheftet'); C.Width := S(88);
  LoadColumnWidths;
  FList.OnSelectItem := SelectionChanged;
  FList.OnDblClick := OpenClick;

  FPreview := TImage.Create(Self);
  FPreview.Parent := Self;
  FPreview.SetBounds(W-M-Side, Y, Side, Max(S(80), H-Y-S(150)));
  FPreview.Anchors := [akTop, akRight, akBottom];
  FPreview.Center := True;
  FPreview.Proportional := True;
  FPreview.Stretch := True;
  FPreviewButton := MakeButton('Vorschau laden', W-M-Side, H-S(140), Side, PreviewClick);
  FPreviewButton.Anchors := [akRight, akBottom];

  FPath := TLabel.Create(Self);
  FPath.Parent := Self;
  FPath.AutoSize := False;
  FPath.ShowHint := True;
  FPath.EllipsisPosition := epPathEllipsis;
  FPath.SetBounds(M, H-S(96), W-2*M, S(20));
  FPath.Anchors := [akLeft, akRight, akBottom];
  FStatus := TLabel.Create(Self);
  FStatus.Parent := Self;
  FStatus.AutoSize := False;
  FStatus.ShowHint := True;
  FStatus.EllipsisPosition := epEndEllipsis;
  FStatus.SetBounds(M, H-S(74), W-2*M, S(20));
  FStatus.Anchors := [akLeft, akRight, akBottom];

  Y := H-B-M;
  FOpen := MakeButton('Öffnen', M, Y, S(90), OpenClick);
  FOpen.Default := True;
  FPin := MakeButton('Anheften', M+S(96), Y, S(106), PinClick);
  FDelete := MakeButton('Löschen', M+S(208), Y, S(92), DeleteClick);
  Btn := MakeButton('Verlauf löschen', M+S(306), Y, S(125), ClearClick);
  Btn := MakeButton('Hilfe', W-M-S(180), Y, S(78), HelpClick);
  Btn.Caption := '&' + Tr('Hilfe');
  Btn.Hint := Tr('Funktionsübersicht der PDF-Zeitmaschine (F1)');
  Btn.ShowHint := True;
  Btn.Anchors := [akRight, akBottom];
  Btn := MakeButton('Schließen', W-M-S(96), Y, S(96), nil);
  Btn.Anchors := [akRight, akBottom];
  Btn.Cancel := True;
  Btn.ModalResult := mrCancel;
  ApplyPDFDialogDesign(Self);
  OnShow := AlignFilterLabels;
  RefreshList(nil);
end;

procedure TPDFTimeMachineForm.AlignFilterLabels(Sender: TObject);
  procedure CenterLabel(ALabel: TLabel; ACombo: TComboBox);
  var
    R: TRect;
    H: Integer;
  begin
    // Windows bestimmt die Hoehe einer Dropdown-Liste anhand der Schrift.
    // Erst beim Anzeigen steht die tatsaechliche native Hoehe fest.
    H := ACombo.Height;
    if GetWindowRect(ACombo.Handle, R) then H := R.Bottom - R.Top;
    ALabel.Top := ACombo.Top + (H - ALabel.Height) div 2;
  end;
begin
  CenterLabel(FFilterLabel, FFilter);
  CenterLabel(FRetentionLabel, FRetention);
end;

procedure TPDFTimeMachineForm.LoadColumnWidths;
var
  Ini: TIniFile;
  I, W: Integer;
  Widths: array[0..4] of Integer;
begin
  if FList.Columns.Count <> Length(HistoryColumnKeys) then Exit;

  for I := Low(Widths) to High(Widths) do
    Widths[I] := HistoryColumnDefaults[I];
  if LastColumnWidthsAvailable then
  begin
    for I := Low(Widths) to High(Widths) do
      Widths[I] := LastColumnWidths96[I];
  end
  else
  begin
    try
      Ini := TIniFile.Create(ViewerIniFileName);
      try
        for I := Low(Widths) to High(Widths) do
          Widths[I] := Ini.ReadInteger('PDFTimeMachine', HistoryColumnKeys[I],
            HistoryColumnDefaults[I]);
      finally
        Ini.Free;
      end;
    except
      // Standardbreiten verwenden, falls die Einstellungen nicht lesbar sind.
    end;
  end;

  for I := Low(Widths) to High(Widths) do
  begin
    W := Widths[I];
    if (W < 0) or (W > 12000) then W := HistoryColumnDefaults[I];
    FList.Columns[I].Width := MulDiv(W, FLayoutDpi, 96);
  end;
end;

procedure TPDFTimeMachineForm.SaveWindowSize;
var
  Ini: TIniFile;
  Dpi, I, W: Integer;
  SaveColumns: Boolean;
begin
  if (ClientWidth <= 0) or (ClientHeight <= 0) then Exit;
  // Die Steuerelemente wurden manuell mit FLayoutDpi eingerichtet.
  // Deshalb zum Speichern exakt denselben Skalierungsfaktor verwenden.
  Dpi := Max(1, FLayoutDpi);
  LastDialogWidth96 := MulDiv(ClientWidth, 96, Dpi);
  LastDialogHeight96 := MulDiv(ClientHeight, 96, Dpi);
  SaveColumns := (FList <> nil) and FList.HandleAllocated and
    (FList.Columns.Count = Length(HistoryColumnKeys));
  if SaveColumns then
  begin
    for I := Low(HistoryColumnKeys) to High(HistoryColumnKeys) do
    begin
      // Die aktuelle Breite direkt aus dem nativen ListView lesen,
      // auch wenn sie per Maus oder Doppelklick veraendert wurde.
      W := Integer(SendMessage(FList.Handle, LVM_GETCOLUMNWIDTH, I, 0));
      LastColumnWidths96[I] := MulDiv(Max(0, W), 96, Dpi);
    end;
    LastColumnWidthsAvailable := True;
  end;
  try
    Ini := TIniFile.Create(ViewerIniFileName);
    try
      Ini.WriteInteger('PDFTimeMachine', 'WindowWidth96', LastDialogWidth96);
      Ini.WriteInteger('PDFTimeMachine', 'WindowHeight96', LastDialogHeight96);
      if SaveColumns then
        for I := Low(HistoryColumnKeys) to High(HistoryColumnKeys) do
          Ini.WriteInteger('PDFTimeMachine', HistoryColumnKeys[I], LastColumnWidths96[I]);
    finally
      Ini.Free;
    end;
  except
    // Ein schreibgeschuetztes Einstellungsverzeichnis darf das Schliessen
    // der Zeitmaschine nicht verhindern.
  end;
end;

procedure TPDFTimeMachineForm.DialogClose(Sender: TObject; var Action: TCloseAction);
begin
  SaveWindowSize;
end;

procedure TPDFTimeMachineForm.DialogKeyDown(Sender: TObject; var Key: Word;
  Shift: TShiftState);
begin
  if Key = VK_F1 then
  begin
    Key := 0;
    HelpClick(Self);
  end;
end;

function TPDFTimeMachineHelpForm.Px(Value: Integer): Integer;
begin
  Result := MulDiv(Value, FDpi, 96);
end;

procedure TPDFTimeMachineHelpForm.SaveWindowSize;
var
  Ini: TIniFile;
begin
  if (ClientWidth <= 0) or (ClientHeight <= 0) then Exit;
  LastHelpWidth96 := MulDiv(ClientWidth, 96, FDpi);
  LastHelpHeight96 := MulDiv(ClientHeight, 96, FDpi);
  try
    Ini := TIniFile.Create(ViewerIniFileName);
    try
      Ini.WriteInteger('PDFTimeMachine', 'HelpWindowWidth96', LastHelpWidth96);
      Ini.WriteInteger('PDFTimeMachine', 'HelpWindowHeight96', LastHelpHeight96);
    finally
      Ini.Free;
    end;
  except
    // Die letzte Groesse bleibt auch ohne schreibbare INI im Speicher.
  end;
end;

procedure TPDFTimeMachineHelpForm.FindNextHelp(Sender: TObject);
begin
  FindHelp(Sender, False);
end;

procedure TPDFTimeMachineHelpForm.FindHelp(Sender: TObject; Backward: Boolean);
var
  I, Count, K, MatchPos, MatchCharIndex, MatchLine, ScrollDelta: Integer;
  L: TLabel;
  Matches: TList<TLabel>;
  Positions: TList<Integer>;
  S, LowerSearch: string;
  CF: TCharFormat2;
  MatchPoint: TPoint;
  procedure CollectMatches(ALabel: TLabel);
  var
    CaptionText: string;
  begin
    CaptionText := AnsiLowerCase(ALabel.Caption);
    K := 1;
    while K <= Length(CaptionText) do
    begin
      MatchPos := Pos(LowerSearch, Copy(CaptionText, K, MaxInt));
      if MatchPos = 0 then Break;
      MatchPos := K + MatchPos - 1;
      Matches.Add(ALabel);
      Positions.Add(MatchPos);
      K := MatchPos + Length(S);
    end;
  end;
begin
  if (FSearchEdit = nil) or (FScroll = nil) then Exit;
  FreeAndNil(FHighlight);
  FHighlightLabel := nil;
  S := Trim(FSearchEdit.Text);
  if S = '' then
  begin
    FSearchIndex := -1;
    Exit;
  end;
  LowerSearch := AnsiLowerCase(S);
  Matches := TList<TLabel>.Create;
  Positions := nil;
  try
    Positions := TList<Integer>.Create;
    for I := 0 to FCount - 1 do
    begin
      CollectMatches(FHeads[I]);
      CollectMatches(FBodies[I]);
    end;
    Count := Matches.Count;
    if Count = 0 then
    begin
      FSearchIndex := -1;
      if Sender <> FSearchEdit then MessageBeep(MB_ICONINFORMATION);
      Exit;
    end;
    if Sender = FSearchEdit then FSearchIndex := -1;
    if Backward then
    begin
      if FSearchIndex <= 0 then FSearchIndex := Count - 1
      else Dec(FSearchIndex);
    end
    else FSearchIndex := (FSearchIndex + 1) mod Count;
    L := Matches[FSearchIndex];
    MatchPos := Positions[FSearchIndex];

    // Wie in der Funktionsuebersicht des Viewers wird nur das
    // gefundene Wort gelb markiert; die Hilfekarten bleiben unveraendert.
    FHighlight := TRichEdit.Create(Self);
    FHighlightLabel := L;
    FHighlight.Parent := L.Parent;
    FHighlight.SetBounds(L.Left, L.Top, L.Width, L.Height);
    FHighlight.BorderStyle := bsNone;
    FHighlight.ReadOnly := True;
    FHighlight.TabStop := False;
    FHighlight.WantReturns := False;
    FHighlight.ScrollBars := ssNone;
    FHighlight.WordWrap := L.WordWrap;
    FHighlight.Font.Assign(L.Font);
    FHighlight.Color := TPanel(L.Parent).Color;
    FHighlight.PlainText := True;
    FHighlight.Text := L.Caption;
    FHighlight.HideSelection := False;
    // RichEdit zaehlt CRLF als ein Zeichen.
    MatchCharIndex := Length(StringReplace(Copy(L.Caption, 1, MatchPos - 1),
      #13#10, #13, [rfReplaceAll]));
    FHighlight.SelStart := MatchCharIndex;
    FHighlight.SelLength := Length(S);
    FillChar(CF, SizeOf(CF), 0);
    CF.cbSize := SizeOf(CF);
    CF.dwMask := CFM_BACKCOLOR or CFM_COLOR;
    CF.crBackColor := RGB(255, 235, 90);
    CF.crTextColor := clBlack;
    SendMessage(FHighlight.Handle, EM_SETCHARFORMAT, SCF_SELECTION, LPARAM(@CF));
    FHighlight.SelLength := 0;
    FHighlight.BringToFront;

    MatchPoint := Point(0, 0);
    SendMessage(FHighlight.Handle, EM_POSFROMCHAR, WPARAM(@MatchPoint), MatchCharIndex);
    L.Canvas.Font.Assign(L.Font);
    MatchLine := Max(0, MatchPoint.Y) + L.Canvas.TextHeight('Ag') div 2;
    ScrollDelta := FHighlight.ClientToScreen(Point(0, MatchLine)).Y -
      FScroll.ClientToScreen(Point(0, FScroll.ClientHeight div 2)).Y;
    FScroll.VertScrollBar.Position := EnsureRange(
      FScroll.VertScrollBar.Position + ScrollDelta, 0,
      Max(0, FScroll.VertScrollBar.Range - FScroll.ClientHeight));
  finally
    Positions.Free;
    Matches.Free;
  end;
end;

procedure TPDFTimeMachineHelpForm.CMDialogKey(var Message: TCMDialogKey);
begin
  if Message.CharCode = VK_ESCAPE then
  begin
    ModalResult := mrCancel;
    Message.Result := 1;
    Exit;
  end;
  if (Message.CharCode = VK_RETURN) and (FSearchEdit <> nil) and
     (ActiveControl = FSearchEdit) then
  begin
    FindNextHelp(nil);
    Message.Result := 1;
    Exit;
  end;
  inherited;
end;

procedure TPDFTimeMachineHelpForm.KeyDown(var Key: Word; Shift: TShiftState);
begin
  if Key = VK_ESCAPE then
  begin
    ModalResult := mrCancel;
    Key := 0;
    Exit;
  end;
  if (Key = VK_F3) and ((Shift = []) or (Shift = [ssShift])) then
  begin
    FindHelp(nil, ssShift in Shift);
    Key := 0;
    Exit;
  end;
  if (Key = VK_RETURN) and (FSearchEdit <> nil) and
     (ActiveControl = FSearchEdit) then
  begin
    FindNextHelp(nil);
    Key := 0;
    Exit;
  end;
  inherited;
end;

function TPDFTimeMachineHelpForm.DoMouseWheel(Shift: TShiftState;
  WheelDelta: Integer; MousePos: TPoint): Boolean;
begin
  if (FScroll <> nil) and
     (FScroll.VertScrollBar.Range > FScroll.ClientHeight) then
  begin
    FScroll.VertScrollBar.Position := EnsureRange(
      FScroll.VertScrollBar.Position - MulDiv(WheelDelta, Px(60), WHEEL_DELTA),
      0, Max(0, FScroll.VertScrollBar.Range - FScroll.ClientHeight));
    Exit(True);
  end;
  Result := inherited DoMouseWheel(Shift, WheelDelta, MousePos);
end;

procedure TPDFTimeMachineHelpForm.AddSection(const ATitle, ABody: string);
var
  Chapter, Card: TPanel;
  L: TLabel;
begin
  if FCount > High(FCards) then Exit;
  // Kapitel wie in der Funktionsuebersicht des Viewers hervorheben.
  Chapter := TPanel.Create(Self);
  Chapter.Parent := FContent;
  Chapter.BevelOuter := bvNone;
  Chapter.ParentBackground := False;
  Chapter.Color := RGB(224, 237, 251);
  FChapterCards[FCount] := Chapter;

  Card := TPanel.Create(Self);
  Card.Parent := FContent;
  Card.BevelOuter := bvNone;
  Card.ParentBackground := False;
  Card.Color := RGB(244, 248, 253);
  FCards[FCount] := Card;

  L := TLabel.Create(Self);
  L.Parent := Chapter;
  L.AutoSize := False;
  L.WordWrap := True;
  L.ShowAccelChar := False;
  L.Font.Name := 'Segoe UI';
  L.Font.Size := 12;
  L.Font.Style := [fsBold];
  L.Font.Color := RGB(24, 83, 150);
  L.Caption := Format('%d. %s', [FCount + 1, ATitle]);
  FHeads[FCount] := L;

  L := TLabel.Create(Self);
  L.Parent := Card;
  L.AutoSize := False;
  L.WordWrap := True;
  L.ShowAccelChar := False;
  L.Font.Name := 'Segoe UI';
  L.Font.Size := 11;
  L.Font.Color := RGB(44, 55, 70);
  L.Caption := ABody;
  FBodies[FCount] := L;
  Inc(FCount);
end;

procedure TPDFTimeMachineHelpForm.BuildContents;
var
  I: Integer;
  L: TLabel;
begin
  FContentsPanel := TPanel.Create(Self);
  FContentsPanel.Parent := FContent;
  FContentsPanel.BevelOuter := bvNone;
  FContentsPanel.ParentBackground := False;
  FContentsPanel.Color := RGB(224, 237, 251);

  FContentsTitle := TLabel.Create(Self);
  FContentsTitle.Parent := FContentsPanel;
  FContentsTitle.AutoSize := False;
  FContentsTitle.WordWrap := True;
  FContentsTitle.ShowAccelChar := False;
  FContentsTitle.Font.Name := 'Segoe UI';
  FContentsTitle.Font.Size := 12;
  FContentsTitle.Font.Style := [fsBold];
  FContentsTitle.Font.Color := RGB(24, 83, 150);
  if PDFLanguage = 'en' then FContentsTitle.Caption := 'Contents'
  else FContentsTitle.Caption := 'Inhaltsverzeichnis';

  // Die Ueberschriften direkt aus den Hilfekarten uebernehmen,
  // damit Inhaltsverzeichnis und Abschnitte immer uebereinstimmen.
  for I := 0 to FCount - 1 do
  begin
    L := TLabel.Create(Self);
    L.Parent := FContentsPanel;
    L.AutoSize := False;
    L.WordWrap := True;
    L.ShowAccelChar := False;
    L.Font.Name := 'Segoe UI';
    L.Font.Size := 10;
    L.Font.Color := RGB(0, 85, 170);
    L.Font.Style := [fsUnderline];
    L.Cursor := crHandPoint;
    L.Caption := FHeads[I].Caption;
    L.Tag := I;
    L.OnClick := JumpToSection;
    FContentsLinks[I] := L;
  end;
end;

procedure TPDFTimeMachineHelpForm.JumpToSection(Sender: TObject);
var
  I, ScrollDelta: Integer;
begin
  if not (Sender is TLabel) or (FScroll = nil) then Exit;
  I := TLabel(Sender).Tag;
  if (I < 0) or (I >= FCount) then Exit;
  // Die Kartenposition nach dem aktuellen Layout und Scrollen verwenden.
  ScrollDelta := FChapterCards[I].ClientToScreen(Point(0, 0)).Y -
    FScroll.ClientToScreen(Point(0, Px(6))).Y;
  FScroll.VertScrollBar.Position := EnsureRange(
    FScroll.VertScrollBar.Position + ScrollDelta, 0,
    Max(0, FScroll.VertScrollBar.Range - FScroll.ClientHeight));
end;

procedure TPDFTimeMachineHelpForm.LayoutCards(Sender: TObject);
var
  I, Y, W, CardW, TextW, HeadH, ChapterH, BodyH, LinkY, LinkH: Integer;
  Bmp: TBitmap;
  function MeasureLabel(L: TLabel): Integer;
  var
    R: TRect;
  begin
    Bmp.Canvas.Font.Assign(L.Font);
    R := Rect(0, 0, TextW, 0);
    Winapi.Windows.DrawText(Bmp.Canvas.Handle, PChar(L.Caption),
      Length(L.Caption), R, DT_CALCRECT or DT_WORDBREAK or DT_NOPREFIX);
    Result := Max(Px(20), R.Bottom - R.Top + Px(4));
  end;
begin
  if FLayoutBusy or (FScroll = nil) or (FContent = nil) then Exit;
  FLayoutBusy := True;
  Bmp := nil;
  try
    Bmp := TBitmap.Create;
    Bmp.SetSize(1, 1);
    // Platz fuer die senkrechte Scrollleiste von Anfang an freihalten.
    W := Max(Px(100), FScroll.Width - Px(24));
    CardW := Max(Px(80), W - Px(44));
    TextW := Max(Px(40), CardW - Px(36));
    Y := Px(6);
    FContent.DisableAlign;
    try
      if FContentsPanel <> nil then
      begin
        HeadH := MeasureLabel(FContentsTitle);
        FContentsTitle.SetBounds(Px(18), Px(10), TextW, HeadH);
        LinkY := Px(10) + HeadH + Px(8);
        for I := 0 to FCount - 1 do
        begin
          LinkH := Max(Px(24), MeasureLabel(FContentsLinks[I]));
          FContentsLinks[I].SetBounds(Px(18), LinkY, TextW, LinkH);
          Inc(LinkY, LinkH + Px(3));
        end;
        FContentsPanel.SetBounds(Px(22), Y, CardW, LinkY + Px(12));
        Inc(Y, FContentsPanel.Height + Px(7));
      end;
      for I := 0 to FCount - 1 do
      begin
        HeadH := MeasureLabel(FHeads[I]);
        ChapterH := Max(Px(47), HeadH + Px(16));
        FChapterCards[I].SetBounds(Px(22), Y, CardW, ChapterH);
        FHeads[I].SetBounds(Px(18), (ChapterH - HeadH) div 2, TextW, HeadH);
        Inc(Y, ChapterH + Px(7));

        BodyH := MeasureLabel(FBodies[I]);
        FCards[I].SetBounds(Px(22), Y, CardW, BodyH + Px(30));
        FBodies[I].SetBounds(Px(18), Px(12), TextW, BodyH);
        Inc(Y, FCards[I].Height + Px(7));
      end;
      FContent.SetBounds(0, FContent.Top, W, Y + Px(6));
      if (FHighlight <> nil) and (FHighlightLabel <> nil) then
        FHighlight.SetBounds(FHighlightLabel.Left, FHighlightLabel.Top,
          FHighlightLabel.Width, FHighlightLabel.Height);
    finally
      FContent.EnableAlign;
    end;
  finally
    Bmp.Free;
    FLayoutBusy := False;
  end;
end;

constructor TPDFTimeMachineHelpForm.CreateForViewer(AOwner: TForm; ADpi: Integer);
var
  TopPanel, BottomPanel: TPanel;
  Img: TImage;
  TitleLabel, SubLabel: TLabel;
  Btn, SearchButton: TButton;
  W, H, Width96, Height96: Integer;
  Ini: TIniFile;
begin
  inherited CreateNew(AOwner);
  FDpi := Max(96, ADpi);
  Scaled := False;
  PixelsPerInch := FDpi;
  Caption := Tr('PDF-Zeitmaschine – Funktionsübersicht');
  Position := poOwnerFormCenter;
  PopupMode := pmExplicit;
  PopupParent := AOwner;
  BorderStyle := bsSizeable;
  BorderIcons := [biSystemMenu, biMaximize];
  KeyPreview := True;
  Font.Assign(AOwner.Font);
  Font.Name := 'Segoe UI';
  Font.Size := 10;
  Color := clWhite;
  Width96 := 750;
  Height96 := 540;
  try
    Ini := TIniFile.Create(ViewerIniFileName);
    try
      Width96 := Ini.ReadInteger('PDFTimeMachine', 'HelpWindowWidth96', 750);
      Height96 := Ini.ReadInteger('PDFTimeMachine', 'HelpWindowHeight96', 540);
    finally
      Ini.Free;
    end;
  except
    Width96 := 750;
    Height96 := 540;
  end;
  if LastHelpWidth96 > 0 then Width96 := LastHelpWidth96;
  if LastHelpHeight96 > 0 then Height96 := LastHelpHeight96;
  if (Width96 < 200) or (Width96 > 12000) then Width96 := 750;
  if (Height96 < 200) or (Height96 > 12000) then Height96 := 540;
  W := Min(Px(Width96), Screen.MonitorFromWindow(AOwner.Handle).WorkareaRect.Width - Px(40));
  H := Min(Px(Height96), Screen.MonitorFromWindow(AOwner.Handle).WorkareaRect.Height - Px(60));
  ClientWidth := W;
  ClientHeight := H;
  Constraints.MinWidth := Min(Width, Px(480));
  Constraints.MinHeight := Min(Height, Px(340));

  TopPanel := TPanel.Create(Self);
  TopPanel.Parent := Self;
  TopPanel.Align := alTop;
  TopPanel.Height := Px(150);
  TopPanel.BevelOuter := bvNone;
  TopPanel.ParentBackground := False;
  TopPanel.Color := RGB(19, 93, 169);

  Img := TImage.Create(Self);
  Img.Parent := TopPanel;
  Img.SetBounds(Px(24), Px(24), Px(54), Px(54));
  Img.Picture.Icon.Assign(Application.Icon);
  Img.Stretch := True;

  TitleLabel := TLabel.Create(Self);
  TitleLabel.Parent := TopPanel;
  TitleLabel.AutoSize := False;
  TitleLabel.EllipsisPosition := epEndEllipsis;
  TitleLabel.SetBounds(Px(95), Px(26), W-Px(112), Px(35));
  TitleLabel.Anchors := [akLeft, akTop, akRight];
  TitleLabel.Font.Name := 'Segoe UI';
  TitleLabel.Font.Size := 19;
  TitleLabel.Font.Style := [fsBold];
  TitleLabel.Font.Color := clWhite;
  TitleLabel.Caption := Tr('PDF-Zeitmaschine');

  SubLabel := TLabel.Create(Self);
  SubLabel.Parent := TopPanel;
  SubLabel.SetBounds(Px(97), Px(68), W-Px(114), Px(24));
  SubLabel.Font.Size := 10;
  SubLabel.Font.Color := RGB(224, 237, 250);
  SubLabel.Caption := Tr('Funktionsübersicht');

  FSearchIndex := -1;
  FSearchEdit := TEdit.Create(Self);
  FSearchEdit.Parent := TopPanel;
  FSearchEdit.SetBounds(Px(97), Px(105), Max(Px(70), W - Px(258)), Px(28));
  FSearchEdit.Anchors := [akLeft, akTop, akRight];
  if PDFLanguage = 'en' then FSearchEdit.TextHint := 'Search feature overview...'
  else FSearchEdit.TextHint := 'Funktionsübersicht durchsuchen...';
  FSearchEdit.OnChange := FindNextHelp;

  SearchButton := TButton.Create(Self);
  SearchButton.Parent := TopPanel;
  SearchButton.SetBounds(W - Px(149), Px(105), Px(125), Px(28));
  SearchButton.Anchors := [akTop, akRight];
  if PDFLanguage = 'en' then SearchButton.Caption := 'Find next'
  else SearchButton.Caption := 'Weitersuchen';
  SearchButton.OnClick := FindNextHelp;

  BottomPanel := TPanel.Create(Self);
  BottomPanel.Parent := Self;
  BottomPanel.Align := alBottom;
  BottomPanel.Height := Px(66);
  BottomPanel.BevelOuter := bvNone;
  BottomPanel.ParentBackground := False;
  BottomPanel.Color := RGB(230, 239, 249);

  Btn := TButton.Create(Self);
  Btn.Parent := BottomPanel;
  Btn.Caption := Tr('Schließen');
  Btn.ModalResult := mrCancel;
  Btn.Cancel := True;
  Btn.Default := True;
  Btn.SetBounds(W-Px(156), Px(15), Px(125), Px(35));
  Btn.Anchors := [akRight, akTop];

  FScroll := TScrollBox.Create(Self);
  FScroll.Parent := Self;
  FScroll.Align := alClient;
  FScroll.BorderStyle := bsNone;
  FScroll.Color := RGB(250, 252, 255);
  FScroll.ParentBackground := False;
  FScroll.AutoScroll := True;
  FScroll.HorzScrollBar.Visible := False;
  FScroll.VertScrollBar.Tracking := True;

  FContent := TPanel.Create(Self);
  FContent.Parent := FScroll;
  FContent.SetBounds(0, 0, FScroll.Width - Px(24), 1);
  FContent.BevelOuter := bvNone;
  FContent.ParentBackground := False;
  FContent.Color := RGB(250, 252, 255);
  FContent.TabStop := False;

  if PDFLanguage = 'en' then
  begin
    AddSection('What is the PDF Time Machine?',
      'A visual reading history across all your PDF documents, similar to a browser history, but with saved reading positions and display settings.' + sLineBreak + sLineBreak +
      'Imagine working with 15 PDF files at the same time. You read, research and switch between documents. The next day, you want to find a particular page again, but cannot remember which PDF it was in.' + sLineBreak + sLineBreak +
      'The PDF Time Machine solves this problem: it automatically remembers the pages you spend time reading. Search or filter the history, load a page preview and return to the saved reading position, including zoom and document layout. Pin important positions to find them again later. Your original PDF files remain unchanged.' + sLineBreak + sLineBreak +
      'Never lose your place in a PDF again.');
    AddSection('Getting started – the history grows as you read',
      'You do not need to save anything manually. Close Help and the Time Machine, open a PDF and stay on a page for a moment without scrolling or zooming. Repeat on other pages.' + sLineBreak + sLineBreak +
      'Open the Time Machine again. Your reading positions appear automatically. Pages you quickly scroll past are skipped.');
    AddSection('Example: Reading and comparing several documents',
      '1. Read page 37 of a manual, then page 112 of your project documents. Pause briefly on each important page.' + sLineBreak + sLineBreak +
      '2. Open the Time Machine and pin both entries. The next day, choose Pinned and select an entry; Load preview helps you identify the page.' + sLineBreak + sLineBreak +
      '3. Choose Open or double-click to return to the saved page, zoom and reading position. Switch between documents without endlessly searching or scrolling.');
    AddSection('Search and filter',
      'Type a file name, part of its path or an exact page number into the search field.' + sLineBreak + sLineBreak +
      'All entries shows the full history. Today and Yesterday show entries from the corresponding calendar day. Last 7 days and Last 30 days show entries from the corresponding period up to the present time. Pinned shows only your pinned positions. The retention period determines how far back unpinned entries are available. Clear the search field to broaden the results.');
    AddSection('Understand the list',
      'Date / time shows when you read the page. File name, Page and Zoom identify the saved reading position. Pinned indicates whether it is protected from automatic expiry.' + sLineBreak + sLineBreak +
      'Select a row to see its full file path. Drag a column border to adjust its width. The dialog size and column widths are remembered.');
    AddSection('Open and Load preview',
      'Open (or double-click a row) returns to the saved reading position. The original PDF must still be available.' + sLineBreak + sLineBreak +
      'Load preview loads the selected page on demand, without opening it at your reading position. No extra preview is generated during normal reading.');
    AddSection('Pin and Unpin',
      'Select an important position and choose Pin to keep it even after the retention period expires. Up to 500 positions can be pinned.' + sLineBreak + sLineBreak +
      'Unpin removes this protection. Use the Pinned filter as a quick list of important reading positions across your documents.');
    AddSection('Delete and Clear history',
      'Delete removes the selected position from the history after confirmation. Clear history removes all entries, including pinned ones, after confirmation.' + sLineBreak + sLineBreak +
      'Neither button deletes or changes the original PDF.');
    AddSection('Retention and privacy',
      'Choose 7, 30 or 90 days under Retention. Older unpinned entries are removed automatically.' + sLineBreak + sLineBreak +
      'Private reading mode pauses new Time Machine entries. Existing positions remain subject to the normal retention rules. The separate recent-file list is not affected. History is stored locally.');
    AddSection('Protected PDFs and limitations',
      'By default, encrypted PDFs are excluded, including PDFs with an opening password or permissions restrictions. To record their reading positions, enable Include protected PDFs in history and confirm the privacy notice.' + sLineBreak + sLineBreak +
      'Only the file name and path, time, page, reading position, zoom, layout and history flags are stored locally in plain text. No passwords or PDF content are stored in the Time Machine. Protected entries are marked; page previews are unavailable for them. If a document requires a password to open, enter it again when the document is reopened. Existing PDF permissions remain in effect.' + sLineBreak + sLineBreak +
      'Turning off the option stops new protected entries; existing entries remain until deleted or expired under the usual retention rules. Private reading mode pauses all new entries.' + sLineBreak + sLineBreak +
      'This is not a PDF backup or a complete session restore. The original file must remain accessible and the saved page must still exist. Fit modes adapt to the current window. Sidebar state and split views of two different documents are not restored. Temporary previews, images and documents with unsaved edits are excluded.');
    AddSection('No entries or missing document?',
      'Check that private reading mode is off. Close both dialogs and read a PDF for a moment; reopen the Time Machine. If necessary, clear the search and select All entries.' + sLineBreak + sLineBreak +
      'If a PDF is protected, check the option Include protected PDFs in history. If the file has been moved, renamed or deleted, its old path may no longer be valid.');
    AddSection('Help and Close',
      'Enter a keyword in the search field at the top. Matches are highlighted in yellow. Find next, Enter in the search field or F3 moves to the next match; Shift+F3 goes back.' + sLineBreak + sLineBreak +
      'Help or F1 opens this overview. Close or Esc closes Help and returns to the Time Machine. Close or Esc in the Time Machine returns to the viewer.');
  end
  else
  begin
    AddSection('Was ist die PDF-Zeitmaschine?',
      'Eine visuelle, dokumentübergreifende Chronik Ihrer gelesenen PDF-Seiten – vergleichbar mit dem Browserverlauf, aber mit gespeicherten Lesepositionen und Ansichtseinstellungen.' + sLineBreak + sLineBreak +
      'Stellen Sie sich vor, Sie arbeiten mit 15 PDF-Dateien gleichzeitig. Sie lesen, recherchieren und wechseln zwischen verschiedenen Dokumenten. Am nächsten Tag möchten Sie eine bestimmte Seite wiederfinden, wissen aber nicht mehr, in welcher PDF-Datei sie sich befindet.' + sLineBreak + sLineBreak +
      'Die PDF-Zeitmaschine löst dieses Problem: Sie merkt sich automatisch die Seiten, auf denen Sie beim Lesen verweilen. Durchsuchen oder filtern Sie den Verlauf, laden Sie eine Seitenvorschau und kehren Sie zur gespeicherten Leseposition einschließlich Zoom und Dokumentansicht zurück. Heften Sie wichtige Lesepositionen an, um sie später schnell wiederzufinden. Ihre Original-PDF-Dateien bleiben unverändert.' + sLineBreak + sLineBreak +
      'Nie wieder die Leseposition in einer PDF verlieren.');
    AddSection('Erste Schritte – der Verlauf wächst beim Lesen',
      'Sie müssen nichts von Hand speichern. Schließen Sie die Hilfe und die Zeitmaschine, öffnen Sie eine PDF-Datei und bleiben Sie kurz auf einer Seite, ohne zu scrollen oder zu zoomen. Wiederholen Sie das auf weiteren Seiten.' + sLineBreak + sLineBreak +
      'Öffnen Sie die Zeitmaschine erneut. Ihre Lesepositionen erscheinen automatisch. Schnell überblätterte Seiten werden übersprungen.');
    AddSection('Praxisbeispiel: Mit mehreren Dokumenten arbeiten',
      '1. Lesen Sie Seite 37 einer Anleitung und anschließend Seite 112 Ihrer Projektunterlagen. Verweilen Sie kurz auf jeder wichtigen Seite.' + sLineBreak + sLineBreak +
      '2. Öffnen Sie die Zeitmaschine und heften Sie beide Einträge an. Wählen Sie am nächsten Tag den Filter Angeheftet. Mit Vorschau laden erkennen Sie die gesuchte Seite.' + sLineBreak + sLineBreak +
      '3. Wählen Sie Öffnen oder klicken Sie doppelt auf einen Eintrag. Sie gelangen direkt zur gespeicherten Seite mit Zoom und Leseposition zurück. So wechseln Sie zwischen Dokumenten, ohne immer wieder suchen und scrollen zu müssen.');
    AddSection('Suchen und filtern',
      'Geben Sie einen Dateinamen, einen Teil des Dateipfads oder eine genaue Seitenzahl in das Suchfeld ein.' + sLineBreak + sLineBreak +
      'Alle Einträge zeigt den gesamten Verlauf. Heute und Gestern zeigen die Einträge des jeweiligen Kalendertags. Letzte 7 Tage und Letzte 30 Tage zeigen die Einträge des jeweiligen Zeitraums bis zum aktuellen Zeitpunkt. Angeheftet zeigt nur angeheftete Lesepositionen. Die Aufbewahrungsfrist bestimmt, wie weit nicht angeheftete Einträge zurückreichen. Leeren Sie das Suchfeld, um wieder mehr Einträge zu sehen.');
    AddSection('Die Liste verstehen',
      'Datum / Uhrzeit zeigt, wann Sie die Seite gelesen haben. Dateiname, Seite und Zoom beschreiben die gespeicherte Leseposition. Angeheftet zeigt, ob der Eintrag vor dem automatischen Ablaufen geschützt ist.' + sLineBreak + sLineBreak +
      'Wählen Sie eine Zeile, um den vollständigen Dateipfad zu sehen. Ziehen Sie die Spaltengrenzen auf die gewünschte Breite. Fenstergröße und Spaltenbreiten werden gespeichert.');
    AddSection('Öffnen und Vorschau laden',
      'Öffnen (oder Doppelklick auf eine Zeile) stellt die gespeicherte Leseposition wieder her. Die ursprüngliche PDF-Datei muss noch erreichbar sein.' + sLineBreak + sLineBreak +
      'Vorschau laden zeigt die gewählte Seite an, ohne die Leseposition zu öffnen. Beim normalen Lesen werden keine zusätzlichen Vorschauen berechnet.');
    AddSection('Anheften und Lösen',
      'Wählen Sie eine wichtige Leseposition und klicken Sie auf Anheften. Sie bleibt auch nach Ablauf der Aufbewahrungsfrist erhalten. Bis zu 500 Positionen lassen sich anheften.' + sLineBreak + sLineBreak +
      'Lösen hebt diesen Schutz auf. Nutzen Sie den Filter Angeheftet als schnelle Übersicht über wichtige Stellen in Ihren Dokumenten.');
    AddSection('Löschen und Verlauf löschen',
      'Löschen entfernt nach einer Rückfrage den ausgewählten Eintrag aus dem Verlauf. Verlauf löschen entfernt nach einer Rückfrage alle Einträge, auch angeheftete.' + sLineBreak + sLineBreak +
      'Keine der beiden Schaltflächen löscht oder verändert die Original-PDF-Datei.');
    AddSection('Aufbewahrung und Privatsphäre',
      'Wählen Sie unter Aufbewahrung 7, 30 oder 90 Tage. Ältere, nicht angeheftete Einträge werden automatisch entfernt.' + sLineBreak + sLineBreak +
      'Der private Lesemodus pausiert die Erfassung neuer Einträge. Vorhandene Einträge unterliegen weiterhin der Aufbewahrungsfrist. Die separate Liste zuletzt geöffneter Dateien bleibt unberührt. Der Verlauf wird lokal gespeichert.');
    AddSection('Geschützte PDFs und Einschränkungen',
      'Standardmäßig werden verschlüsselte PDFs nicht erfasst. Das gilt auch für PDFs mit einem Kennwort zum Öffnen oder mit Berechtigungseinschränkungen. Aktivieren Sie Geschützte PDFs im Verlauf erfassen und bestätigen Sie den Datenschutzhinweis, wenn auch solche Lesepositionen gespeichert werden sollen.' + sLineBreak + sLineBreak +
      'Gespeichert werden nur Dateiname und Dateipfad, Zeitpunkt, Seite, Leseposition, Zoom, Ansicht und Verlaufskennzeichen, lokal und unverschlüsselt. Die Zeitmaschine speichert keine Kennwörter oder PDF-Inhalte. Geschützte Einträge sind gekennzeichnet; für sie gibt es keine Seitenvorschau. Beim erneuten Öffnen ist gegebenenfalls das Kennwort erneut einzugeben. Die PDF-Berechtigungen gelten unverändert.' + sLineBreak + sLineBreak +
      'Wenn Sie die Option ausschalten, werden keine neuen geschützten Einträge erfasst. Vorhandene Einträge bleiben bis zum Löschen oder dem normalen Ablauf der Aufbewahrungsfrist erhalten. Der private Lesemodus pausiert alle neuen Einträge.' + sLineBreak + sLineBreak +
      'Die Zeitmaschine ist keine PDF-Sicherung und stellt keine vollständige Arbeitssitzung wieder her. Die ursprüngliche Datei muss erreichbar sein und die gespeicherte Seite noch existieren. Anpassungsmodi richten sich nach dem aktuellen Fenster. Die Seitenleiste und eine geteilte Ansicht mit zwei verschiedenen Dokumenten werden nicht wiederhergestellt. Temporäre Vorschauen, Bilder und Dokumente mit ungespeicherten Änderungen werden nicht erfasst.');
    AddSection('Noch keine Einträge oder Datei nicht erreichbar?',
      'Prüfen Sie, ob der private Lesemodus ausgeschaltet ist. Schließen Sie beide Dialoge, lesen Sie kurz in einer PDF und öffnen Sie die Zeitmaschine wieder. Leeren Sie bei Bedarf das Suchfeld und wählen Sie Alle Einträge.' + sLineBreak + sLineBreak +
      'Prüfen Sie bei einer geschützten PDF die Option Geschützte PDFs im Verlauf erfassen. Wurde eine Datei verschoben, umbenannt oder gelöscht, ist ihr alter Pfad möglicherweise nicht mehr gültig.');
    AddSection('Hilfe und Schließen',
      'Geben Sie oben einen Suchbegriff ein. Treffer werden gelb markiert. Weitersuchen, Enter im Suchfeld oder F3 springt zum nächsten Treffer, Umschalt+F3 zum vorherigen.' + sLineBreak + sLineBreak +
      'Hilfe oder F1 öffnet diese Übersicht. Schließen oder Esc beendet die Hilfe und führt zurück zur Zeitmaschine. Schließen oder Esc in der Zeitmaschine bringt Sie zurück zum Viewer.');
  end;

  BuildContents;
  LayoutCards(nil);
  FScroll.OnResize := LayoutCards;
  ActiveControl := FSearchEdit;
end;

procedure TPDFTimeMachineForm.HelpClick(Sender: TObject);
var
  D: TPDFTimeMachineHelpForm;
begin
  D := TPDFTimeMachineHelpForm.CreateForViewer(Self, FLayoutDpi);
  try
    D.ShowModal;
    D.SaveWindowSize;
  finally
    D.Free;
  end;
end;

function TPDFTimeMachineForm.SelectedIndex: Integer;
begin
  Result := -1;
  if FList.Selected <> nil then Result := NativeInt(FList.Selected.Data) - 1;
  if (Result < 0) or (Result >= Entries.Count) then Result := -1;
end;

procedure TPDFTimeMachineForm.RefreshList(Sender: TObject);
var
  I: Integer;
  E: TPDFHistoryEntry;
  Q: string;
  Item: TListItem;
  CurrentTime, TodayDate: TDateTime;
begin
  CurrentTime := Now;
  TodayDate := DateOf(CurrentTime);
  Q := Trim(LowerCase(FSearch.Text));
  FList.Items.BeginUpdate;
  try
    FList.Items.Clear;
    for I := 0 to Entries.Count - 1 do
    begin
      E := Entries[I];
      case FFilter.ItemIndex of
        1: if DateOf(E.Visited) <> TodayDate then Continue;
        2: if DateOf(E.Visited) <> TodayDate - 1 then Continue;
        3: if E.Visited < CurrentTime - 7 then Continue;
        4: if E.Visited < CurrentTime - 30 then Continue;
        5: if not E.Pinned then Continue;
      end;
      if (Q <> '') and (Pos(Q, LowerCase(E.FileName)) = 0) and
         (Q <> IntToStr(E.Page + 1)) then Continue;
      Item := FList.Items.Add;
      Item.Data := Pointer(NativeInt(I + 1));
      Item.Caption := DateTimeToStr(E.Visited);
      if E.Encrypted then
        Item.SubItems.Add('[' + Tr('Geschützt') + '] ' + ExtractFileName(E.FileName))
      else
        Item.SubItems.Add(ExtractFileName(E.FileName));
      Item.SubItems.Add(IntToStr(E.Page + 1));
      Item.SubItems.Add(IntToStr(Round(E.Zoom / 100)) + '%');
      if E.Pinned then Item.SubItems.Add(Tr('Ja')) else Item.SubItems.Add('');
    end;
    if FList.Items.Count > 0 then FList.Items[0].Selected := True;
  finally
    FList.Items.EndUpdate;
  end;
  SelectionChanged(nil, nil, False);
  UpdateHistoryStatus;
end;

procedure TPDFTimeMachineForm.UpdateHistoryStatus;
begin
  if Entries.Count = 0 then
  begin
    if not PDFHistoryEnabled then
      FStatus.Caption := Tr('Privater Lesemodus aktiv – keine neuen Verlaufseinträge.')
    else
      FStatus.Caption := Tr('Noch kein Verlauf – Dialog schließen und kurz auf einer PDF-Seite bleiben.');
  end
  else if FList.Items.Count = 0 then
    FStatus.Caption := Tr('Keine passenden Einträge. Suche oder Filter ändern.')
  else
    FStatus.Caption := Format(Tr('%d Einträge | %d Tage (angeheftete bleiben erhalten)'),
      [FList.Items.Count, HistoryDays]);
  FStatus.Hint := FStatus.Caption;
end;

procedure TPDFTimeMachineForm.SelectionChanged(Sender: TObject; Item: TListItem; Selected: Boolean);
var I: Integer;
begin
  I := SelectedIndex;
  FPreview.Picture.Assign(nil);
  FOpen.Enabled := I >= 0;
  FPin.Enabled := I >= 0;
  FDelete.Enabled := I >= 0;
  FPreviewButton.Enabled := I >= 0;
  FPath.Caption := '';
  FPath.Hint := '';
  FPin.Caption := Tr('Anheften');
  if I < 0 then Exit;
  FPath.Caption := Entries[I].FileName;
  FPath.Hint := FPath.Caption;
  if Entries[I].Encrypted then
  begin
    FPreviewButton.Enabled := False;
    FPath.Hint := FPath.Hint + sLineBreak +
      Tr('Für geschützte PDFs ist keine Vorschau verfügbar.');
  end;
  if Entries[I].Pinned then FPin.Caption := Tr('Lösen');
end;

procedure TPDFTimeMachineForm.OpenClick(Sender: TObject);
var I: Integer;
begin
  I := SelectedIndex;
  if I < 0 then Exit;
  FEntry := Entries[I];
  if not FileExists(FEntry.FileName) then
  begin
    PDFModernMessageDlg(Tr('Die PDF-Datei ist nicht erreichbar.'), mtWarning, [mbOK], 0);
    Exit;
  end;
  ModalResult := mrOk;
end;

procedure TPDFTimeMachineForm.SaveChanges;
begin
  HistoryDirty := True;
  Inc(PDFHistoryGeneration);
  if not SavePDFHistory then
    PDFModernMessageDlg(Tr('Der PDF-Verlauf konnte nicht gespeichert werden.'), mtWarning, [mbOK], 0);
end;

procedure TPDFTimeMachineForm.PinClick(Sender: TObject);
var I, J, Count: Integer; E: TPDFHistoryEntry;
begin
  I := SelectedIndex;
  if I < 0 then Exit;
  E := Entries[I];
  if not E.Pinned then
  begin
    Count := 0;
    for J := 0 to Entries.Count - 1 do
      if Entries[J].Pinned then Inc(Count);
    if Count >= 500 then
    begin
      PDFModernMessageDlg(Tr('Maximal 500 Einträge können angeheftet werden.'), mtInformation, [mbOK], 0);
      Exit;
    end;
  end;
  E.Pinned := not E.Pinned;
  Entries[I] := E;
  SaveChanges;
  RefreshList(nil);
end;

procedure TPDFTimeMachineForm.DeleteClick(Sender: TObject);
var I: Integer;
begin
  I := SelectedIndex;
  if I < 0 then Exit;
  if PDFModernMessageDlg(Tr('Möchten Sie den ausgewählten Verlaufseintrag löschen?') +
    sLineBreak + sLineBreak + ExtractFileName(Entries[I].FileName) +
    sLineBreak + Tr('Seite') + ' ' + IntToStr(Entries[I].Page + 1),
    mtConfirmation, [mbYes, mbCancel], 0, False, False, True) <> mrYes then Exit;
  Entries.Delete(I);
  SaveChanges;
  RefreshList(nil);
end;

procedure TPDFTimeMachineForm.ClearClick(Sender: TObject);
begin
  if PDFModernMessageDlg(Tr('Den gesamten PDF-Verlauf einschließlich angehefteter Einträge löschen?'),
    mtConfirmation, [mbYes, mbNo], 0) <> mrYes then Exit;
  Entries.Clear;
  SaveChanges;
  RefreshList(nil);
end;

procedure TPDFTimeMachineForm.PrivateClick(Sender: TObject);
var Ini: TIniFile;
begin
  PDFHistoryEnabled := not FPrivate.Checked;
  Inc(PDFHistoryGeneration);
  try
    Ini := TIniFile.Create(ViewerIniFileName);
    try
      Ini.WriteBool('PDFTimeMachine', 'Enabled', PDFHistoryEnabled);
    finally
      Ini.Free;
    end;
  except
    PDFModernMessageDlg(Tr('Die Einstellung konnte nicht gespeichert werden.'), mtWarning, [mbOK], 0);
  end;
  UpdateHistoryStatus;
end;

procedure TPDFTimeMachineForm.IncludeProtectedClick(Sender: TObject);
var
  Ini: TIniFile;
  NewValue: Boolean;
begin
  NewValue := FIncludeProtected.Checked;
  if NewValue = PDFHistoryIncludeProtected then Exit;
  try
    if NewValue and
       (PDFModernMessageDlg(Tr('Auch geschützte PDFs erfassen? Dateinamen, Dateipfade und Lesepositionen werden unverschlüsselt im lokalen Verlauf gespeichert. Kennwörter werden nicht gespeichert.'),
          mtConfirmation, [mbYes, mbCancel], 0, False, False, True) <> mrYes) then Exit;
    try
      Ini := TIniFile.Create(ViewerIniFileName);
      try
        Ini.WriteBool('PDFTimeMachine', 'IncludeProtected', NewValue);
      finally
        Ini.Free;
      end;
      PDFHistoryIncludeProtected := NewValue;
      Inc(PDFHistoryGeneration);
    except
      PDFModernMessageDlg(Tr('Die Einstellung konnte nicht gespeichert werden.'), mtWarning, [mbOK], 0);
    end;
  finally
    FIncludeProtected.OnClick := nil;
    FIncludeProtected.Checked := PDFHistoryIncludeProtected;
    FIncludeProtected.OnClick := IncludeProtectedClick;
  end;
end;

procedure TPDFTimeMachineForm.RetentionChanged(Sender: TObject);
const
  Days: array[0..2] of Integer = (7, 30, 90);
var
  NewDays: Integer;
  Ini: TIniFile;
begin
  if FRetention.ItemIndex < 0 then Exit;
  NewDays := Days[FRetention.ItemIndex];
  if NewDays = HistoryDays then Exit;
  if (NewDays < HistoryDays) and
     (PDFModernMessageDlg(Tr('Ältere, nicht angeheftete Einträge jetzt löschen?'),
        mtConfirmation, [mbYes, mbNo], 0) <> mrYes) then
  begin
    FRetention.OnChange := nil;
    case HistoryDays of
      7: FRetention.ItemIndex := 0;
      90: FRetention.ItemIndex := 2;
    else FRetention.ItemIndex := 1;
    end;
    FRetention.OnChange := RetentionChanged;
    Exit;
  end;
  HistoryDays := NewDays;
  try
    Ini := TIniFile.Create(ViewerIniFileName);
    try
      Ini.WriteInteger('PDFTimeMachine', 'Days', HistoryDays);
    finally
      Ini.Free;
    end;
  except
    PDFModernMessageDlg(Tr('Die Einstellung konnte nicht gespeichert werden.'), mtWarning, [mbOK], 0);
  end;
  TrimHistory(Entries);
  SaveChanges;
  RefreshList(nil);
end;

procedure TPDFTimeMachineForm.PreviewClick(Sender: TObject);
var
  I, W, H: Integer;
  PW, PH: Single;
  E: TPDFHistoryEntry;
  Doc: TFreePDF64PDFiumCore;
  Bmp: TBitmap;
begin
  I := SelectedIndex;
  if I < 0 then Exit;
  E := Entries[I];
  if E.Encrypted then
  begin
    PDFModernMessageDlg(Tr('Für geschützte PDFs ist keine Vorschau verfügbar.'), mtInformation, [mbOK], 0);
    Exit;
  end;
  Doc := nil;
  Bmp := nil;
  Screen.Cursor := crHourGlass;
  try
    try
      Doc := TFreePDF64PDFiumCore.Create;
      Doc.OpenFile(E.FileName);
      if (Doc.SecurityRevision >= 0) or (E.Page >= Doc.PageCount) or
         not Doc.PageSize(E.Page, PW, PH) or (PW <= 0) or (PH <= 0) then
        raise Exception.Create('');
      W := Max(1, Min(240, Round(320 * PW / PH)));
      H := Max(1, Min(320, Round(W * PH / PW)));
      Bmp := TBitmap.Create;
      Doc.RenderPage(E.Page, Bmp, W, H);
      FPreview.Picture.Bitmap.Assign(Bmp);
    except
      FPreview.Picture.Assign(nil);
      PDFModernMessageDlg(Tr('Keine Vorschau verfügbar.'), mtInformation, [mbOK], 0);
    end;
  finally
    Bmp.Free;
    Doc.Free;
    Screen.Cursor := crDefault;
  end;
end;

function ShowPDFTimeMachine(AOwner: TForm; out Entry: TPDFHistoryEntry): Boolean;
var D: TPDFTimeMachineForm;
begin
  Result := False;
  try
    LoadHistory;
    if not SavePDFHistory then
      PDFModernMessageDlg(Tr('Der PDF-Verlauf konnte nicht gespeichert werden.'), mtWarning, [mbOK], 0);
    D := TPDFTimeMachineForm.CreateForViewer(AOwner);
    try
      Result := D.ShowModal = mrOk;
      if Result then Entry := D.FEntry;
    finally
      D.Free;
    end;
  except
    PDFModernMessageDlg(Tr('Der PDF-Verlauf konnte nicht geöffnet werden.'), mtWarning, [mbOK], 0);
  end;
end;

initialization
  Entries := nil;
  Pending := nil;

finalization
  Pending.Free;
  Entries.Free;

end.
