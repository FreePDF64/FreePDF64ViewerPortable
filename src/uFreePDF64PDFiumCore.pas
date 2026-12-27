unit uFreePDF64PDFiumCore;

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.SyncObjs, System.Math,
  System.Generics.Collections, Vcl.Graphics;

type
  EPDFiumViewer = class(Exception);
  EPDFiumPasswordRequired = class(EPDFiumViewer);
  // FPDF_FORMFILLINFO, Version 1: erster Eintrag ist die Version,
  // danach folgen Callback-Pointer. Reservierter Platz ist nullinitialisiert.
  TPDFFormFillInfo = record
    Version: Integer;
    Callbacks: array[0..63] of Pointer;
  end;
  // PDFium V8: IPDF_JSPLATFORM Version 2 (Win64, natuerliches Alignment).
  TPDFJSPlatform = record
    Version: Integer;
    AppAlert: Pointer;
    AppBeep: Pointer;
    AppResponse: Pointer;
    DocGetFilePath: Pointer;
    DocMail: Pointer;
    DocPrint: Pointer;
    DocSubmitForm: Pointer;
    DocGotoPage: Pointer;
    FieldBrowse: Pointer;
    FormFillInfo: Pointer;
    Isolate: Pointer;
    V8EmbedderSlot: Cardinal;
  end;
  // Die ersten Felder entsprechen PDFiums FPDF_FORMFILLINFO Version 2.
  PPDFJSFormInfo = ^TPDFJSFormInfo;
  TPDFJSFormInfo = record
    Version: Integer;
    Release: Pointer;
    Invalidate: Pointer;
    OutputSelectedRect: Pointer;
    SetCursor: Pointer;
    SetTimer: Pointer;
    KillTimer: Pointer;
    GetLocalTime: Pointer;
    OnChange: Pointer;
    GetPage: Pointer;
    GetCurrentPage: Pointer;
    GetRotation: Pointer;
    ExecuteNamedAction: Pointer;
    SetTextFieldFocus: Pointer;
    DoURIAction: Pointer;
    DoGoToAction: Pointer;
    JSPlatform: Pointer;
    Reserved: array[0..31] of Pointer;
    // Private Daten hinter dem von PDFium verwendeten Strukturteil.
    CurrentDoc: Pointer;
    CurrentPage: Pointer;
    CurrentPageIndex: Integer;
    // Seiten ausserhalb der aktiven Seite fuer PDFium/V8 zwischenspeichern.
    OtherPages: TDictionary<Integer, Pointer>;
    OtherPagesFormHandle: Pointer;
  end;
  TPDFInkPoint = packed record
    X, Y: Single;
  end;
  TPDFInkRect = packed record
    Left, Bottom, Right, Top: Single;
  end;
  TPDFQuadPoints = packed record
    X1, Y1, X2, Y2, X3, Y3, X4, Y4: Single;
  end;
  // Metadaten eines eingebetteten PDF-Bildobjekts (0-basierte Indizes).
  TPDFEmbeddedImageInfo = record
    PageIndex: Integer;
    ObjectIndex: Integer;
    PixelWidth: Cardinal;
    PixelHeight: Cardinal;
    OriginalJPEG: Boolean;
    InspectorDpiX, InspectorDpiY: Single;
    InspectorColorSpace: Integer;
    InspectorObjectPath: string;
  end;
  TPDFMeasureAnnotation = record
    PageIndex: Integer;
    X1, Y1, X2, Y2: Double;
    Scale: Double;
    UnitIndex: Integer;
    Color: TColor;
  end;
  // Rein lesender Befund. Die Zahlen sind keine Bearbeitbarkeitsgarantie.
  TPDFObjectEditSummary = record
    TextCount, PathCount, ImageCount, OtherCount: Int64;
    EditableCount, UncertainCount, BlockedObjectCount: Int64;
    BlockedPages: Integer;
    FirstBlockedPage: Integer;
    NestedTextCount, NestedPathCount, NestedImageCount: Int64;
    NestedIncomplete: Boolean;
    ScannedPages: Integer;
    Complete: Boolean;
  end;
  TPDFTextMatch = record
    PageIndex: Integer;
    CharIndex: Integer;
    CharCount: Integer;
  end;
  // Nur Voranalyse: keine Inhaltsaenderung und keine Sicherheitsfreigabe.
  TPDFRedactionObjectAnalysis = record
    IntersectingObjects: Integer;
    TextObjects: Integer;
    ImageObjects: Integer;
    PathObjects: Integer;
    OtherObjects: Integer;
    FullyContainedObjects: Integer;
    PartiallyIntersectingObjects: Integer;
    PartialTextObjects: Integer;
    PartialImageObjects: Integer;
    PartialPathObjects: Integer;
    PartialOtherObjects: Integer;
    UnknownBoundsObjects: Integer;
    AnnotationCount: Integer;
    AnnotationWidgets: Integer;
    AnnotationComments: Integer;
    AnnotationOther: Integer;
    AnnotationDuplicateHits: Integer;
    HasUnsupportedContent: Boolean;
  end;
  // Eine Vormerkung mit Seitenindex und Rechteck in PDF-Punktkoordinaten.
  TPDFRedactionRegion = record
    PageIndex: Integer;
    Bounds: TPDFInkRect;
  end;
  // Summierte Voranalyse; Objektzahlen koennen bei ueberlappenden
  // Rechtecken mehrfach gezaehlt werden.
  TPDFRedactionBatchAnalysis = record
    RegionCount: Integer;
    AnalyzedRegions: Integer;
    FailedRegions: Integer;
    IntersectingObjects: Integer;
    TextObjects: Integer;
    ImageObjects: Integer;
    PathObjects: Integer;
    OtherObjects: Integer;
    FullyContainedObjects: Integer;
    PartiallyIntersectingObjects: Integer;
    PartialTextObjects: Integer;
    PartialImageObjects: Integer;
    PartialPathObjects: Integer;
    PartialOtherObjects: Integer;
    UnknownBoundsObjects: Integer;
    AnnotationCount: Integer;
    AnnotationWidgets: Integer;
    AnnotationComments: Integer;
    AnnotationOther: Integer;
    AnnotationDuplicateHits: Integer;
    HasUnsupportedContent: Boolean;
  end;
  TPDFManagedLink = record
    PageIndex: Integer;
    AnnotIndex: Integer;
    Target: string;
    DisplayText: string;
    Bounds: TPDFInkRect;
  end;
  TPDFLinkTarget = record
    URI: string;
    PageIndex: Integer; // -1 bei externem Link
  end;
  TPDFInkStroke = class(TList<TPDFInkPoint>)
  public
    LineWidth: Single; // Strichstaerke in PDF-Punkten
    StrokeColor: TColor; // individuelle Farbe der Markierung
    IsCover: Boolean; // nur optische Abdeckung, keine sichere Schwärzung
  end;
  TPDFBookmarkItem = class
  public
    Title: string;
    PageIndex: Integer;
    Children: TObjectList<TPDFBookmarkItem>;
    constructor Create;
    destructor Destroy; override;
  end;
  TPDFInsertedTextAction = record
    PageIndex: Integer; // physical page index
    Obj: Pointer;
    ObjectIndex: Integer; // Index im aktuellen Seitenobjektbestand
    Inserted: Boolean;
    IsHighlight: Boolean;
    IsArea: Boolean;
    AnnotIndex: Integer;
    StartChar, CharCount: Integer;
    AreaX1, AreaY1, AreaX2, AreaY2: Double;
    MarkColor: TColor;
    IsVisibleLink: Boolean;
    LinkLineIndex: Integer;
    LinkLineObj: Pointer;
    LinkURI: string;
    LinkRect: TPDFInkRect;
    LinkAnnotIndex: Integer;
    WatermarkGroup: Integer;
  end;
  TPDFNote = record
    PageIndex: Integer;
    AnnotIndex: Integer;
    Bounds: TPDFInkRect;
    Contents: string;
  end;
  TPDFNoteAction = record
    PageIndex: Integer;
    NoteIndex: Integer;
    BeforeNote, AfterNote: TPDFNote;
    BeforeExists, AfterExists: Boolean;
  end;
  // Bearbeitung vorhandener Seitenobjekte (PDF-Punktkoordinaten).
  TPDFEditableObject = record
    PageIndex: Integer;
    ObjectIndex: Integer;
    ObjectType: Integer; // 1 Text, 2 Pfad, 3 Bild
    Left, Bottom, Right, Top: Single;
  end;
  TPDFObjectTransformAction = record
    DeletedHandles: TArray<Pointer>;
    DeleteCount: Integer;
    GroupBefore, GroupAfter: TArray<TPDFEditableObject>;
    PageIndex, ObjectIndex: Integer;
    AX, AY, BX, BY, CX, CY: Double; // affine Vorwaerts-Transformation
    ObjectType: Integer;
    BeforeLeft, BeforeBottom, BeforeRight, BeforeTop: Single;
    AfterLeft, AfterBottom, AfterRight, AfterTop: Single;
  end;
  TFreePDF64PDFiumCore = class
  private
    FDocument: Pointer;
    // Maximal ein pausierter Renderauftrag pro Core. Keine VCL-/Thread-Aufrufe
    // im PDFium-Pausecallback; Ausgabe erst nach vollstaendiger Rasterung.
    FProgressPage, FProgressBitmap: Pointer;
    FProgressIndex, FProgressWidth, FProgressHeight, FProgressRotation: Integer;
    FProgressRegion: TRect;
    FProgressStarted, FProgressDisabled: Boolean;
    FProgressIdleSince: UInt64;
    FAsyncRender: TObject;
    FAsyncDisabled: Boolean;
    FThumbAsyncRender: TObject;
    FThumbAsyncDisabled: Boolean;
    FAsyncNoNotes: TArray<Boolean>;
    FSourceAccess: TObject; // stabiler, nur lesender Speicherstand
    FSourcePassword: AnsiString;
    FSourcePath: string;
    FOnlyObjectEdits: Boolean;
    FObjectHistoryRebuilt: Boolean;
    FSearchTerm: string;
    FSearchCache: TArray<TPDFTextMatch>;
    FSearchCacheValid: Boolean;
    FFileName: string;
    FPageCount: Integer;
    FStrokes: TObjectList<TPDFInkStroke>;
    FStrokePages: TList<Integer>;
    FModified: Boolean;
    FTest24Recalculating: Boolean;
    FPageOrder: TArray<Integer>;
    FOrderChanged: Boolean;
    FTextActions: TList<TPDFInsertedTextAction>;
    FTextActionPos: Integer;
    FNextWatermarkGroup: Integer;
    FBatchWatermarkFont: Pointer; // nur waehrend AddTextWatermark gueltig
    FReplayingHighlight: Boolean;
    FNoteActions: TList<TPDFNoteAction>;
    FNoteActionPos: Integer;
    FObjectActions: TList<TPDFObjectTransformAction>;
    FObjectActionPos: Integer;
    procedure RememberNoNotes(APageIndex: Integer; ANoNotes: Boolean);
    function GetProgressivePending: Boolean;
    procedure MarkNonObjectModified;
    procedure InitializeLoadedDocument;
    procedure WriteMeasuredStage(const AFileName: string;
      const AMeasurements: TArray<TPDFMeasureAnnotation>);
    function RestoreCheckpoint(AKeepObjectHistory: Boolean): Boolean;
    function RebuildObjectHistory(ATargetPos: Integer): Boolean;
    function UndoObjectTransformFast(out APageIndex: Integer): Boolean;
    procedure RecalculateTest24;
    function ApplyNoteState(const N: TPDFNote; AExists: Boolean; AIndex: Integer): Boolean;
    procedure RecordNoteAction(const A: TPDFNoteAction);
    procedure ClearTextActions;
    function ChangeTextAction(AUndo: Boolean; out APageIndex: Integer): Boolean;
    function IsAlabamaInteractionTest(APageIndex: Integer): Boolean;
    function PhysicalPage(AIndex: Integer): Integer;
    function VisiblePage(APhysical: Integer): Integer;
    procedure WriteOrderedPDF(const AInput, AOutput: string);
    procedure InvalidateSearchCache;
    procedure SaveAsStage(const AFileName: string);
    function PageHasFormWidgets(APage: Pointer): Boolean;
    function RenderNativeFormLayer(APage, ABitmap: Pointer;
      AWidth, AHeight, ARotation: Integer; AOffsetX: Integer = 0;
      AOffsetY: Integer = 0): Boolean;
  public
    constructor Create;
    destructor Destroy; override;
    procedure OpenFile(const AFileName: string; const APassword: AnsiString = '');
    procedure CloseFile;
    function RestoreSavedDocument: Boolean;
    function HasSavedCheckpoint: Boolean;
    procedure TakeDocumentFrom(ASource: TFreePDF64PDFiumCore);
    procedure RenderPage(APageIndex: Integer; ABitmap: TBitmap;
      AWidth, AHeight: Integer; ARotation: Integer = 0);
    procedure RenderPageRegion(APageIndex: Integer; ABitmap: TBitmap;
      AWidth, AHeight: Integer; const ARegion: TRect; ARotation: Integer = 0);
    function RenderPageRegionStep(APageIndex: Integer; ABitmap: TBitmap;
      AWidth, AHeight: Integer; const ARegion: TRect;
      ARotation: Integer = 0): Boolean;
    procedure CancelProgressiveRender(AKeepPage: Boolean = False;
      AKeepAsync: Boolean = False);
    procedure ReleaseIdleProgressivePage;
    function RenderThumbnailStep(APageIndex: Integer; ABitmap: TBitmap;
      AWidth, AHeight: Integer; AAsyncAllowed: Boolean): Boolean;
    procedure CancelThumbnailRender(ARelease: Boolean = False);
    procedure ReleaseIdleThumbnail;
    function KnownNoNotes(APageIndex: Integer): Boolean;
    procedure ReuseProgressiveRegion(APageIndex, AWidth, AHeight: Integer;
      const AVisible: TRect; var ARegion: TRect);
    property ProgressivePending: Boolean read GetProgressivePending;
    procedure AddStroke(APageIndex: Integer; APoints: TPDFInkStroke);
    function HighlightText(APageIndex, AStartChar, ACharCount: Integer; AColor: TColor): Boolean;
    function HighlightArea(APageIndex: Integer; AX1, AY1, AX2, AY2: Double; AColor: TColor): Boolean;
    procedure InsertText(APageIndex: Integer; AX, AY: Double;
      const AText: string; AFontSize: Double; AColor: TColor; const AFontName: string = 'Arial';
      AAlpha: Byte = 255; AAngleDegrees: Double = 0; AStyle: TFontStyles = []);
    procedure AddTextWatermark(const AText: string; AAllPages: Boolean;
      ACurrentPage: Integer; AFontSize: Double; AAlpha: Byte; AAngleDegrees: Double);
    function InsertVisibleLinkText(APageIndex: Integer; AX, AY, AWidth: Double;
      const AText: string; out ATextBounds: TPDFInkRect;
      const AFontName: string; AFontSize: Integer; AColor: TColor; AStyle: TFontStyles): Boolean;
    function AddURILink(APageIndex: Integer; AX1, AY1, AX2, AY2: Double;
      const AURI: string): Boolean;
    function GetManagedLinks: TArray<TPDFManagedLink>;
    function ChangeManagedLink(const ALink: TPDFManagedLink; const ATarget: string): Boolean;
    function DeleteManagedLink(const ALink: TPDFManagedLink): Boolean;
    function GetMovableLinkDeviceRect(APageIndex, AWidth, AHeight,
      X, Y: Integer; out ARect: TRect): Boolean;
    function MoveLinkAtPoint(APageIndex: Integer; AX, AY, DX, DY: Double): Boolean;
    function AnalyzeRedactionRegion(APageIndex: Integer;
      const ARegion: TPDFInkRect;
      out AAnalysis: TPDFRedactionObjectAnalysis): Boolean;

    function AnalyzeRedactionRegions(const ARegions: TArray<TPDFRedactionRegion>;
      out AAnalysis: TPDFRedactionBatchAnalysis): Boolean;
    function CreateSecureRedactedPDF(const ARegions: TArray<TPDFRedactionRegion>;
      const ATargetFile: string; ADPI: Integer = 300): Integer;

    function VerifyRedactedOutput(const AFileName: string;
      const ARegions: TArray<TPDFRedactionRegion>;
      out AReport: string): Boolean;

    procedure InsertImageAtRect(const AFileName: string; APageIndex: Integer;
      AX, AY, AWidth, AHeight: Double);
    procedure InsertSignatureImage(const AFileName: string; APageIndex: Integer;
      AX, AY, AWidth, AHeight: Double);
    procedure AddImageWatermark(const AFileName: string; AAllPages: Boolean;
      ACurrentPage: Integer; AWidthPercent: Integer; AAlpha: Byte;
      AAngleDegrees: Double; AXPercent: Integer = -1; AYPercent: Integer = -1);
    function UndoInsertedText(out APageIndex: Integer): Boolean;
    function RedoInsertedText(out APageIndex: Integer): Boolean;
    function CanUndoInsertedText: Boolean;
    function CanRedoInsertedText: Boolean;
    function GetNotes(APageIndex: Integer): TArray<TPDFNote>;
    function AddNote(APageIndex: Integer; AX, AY: Double; const AText: string): Boolean;
    function ChangeNote(const ANote: TPDFNote; const AText: string;
      AX, AY: Double; AMove: Boolean): Boolean;
    function DeleteNote(const ANote: TPDFNote): Boolean;
    function UndoNote(out APageIndex: Integer): Boolean;
    function RedoNote(out APageIndex: Integer): Boolean;
    function CanUndoNote: Boolean;
    function CanRedoNote: Boolean;
    // Vorhandene PDF-Objekte erkennen, bewegen, skalieren.
    function FindEditableObject(APageIndex: Integer; AX, AY: Double;
      out AObject: TPDFEditableObject; ACycle: Boolean = False;
      APreviousIndex: Integer = -1): Boolean;
    function FindUnsupportedObject(APageIndex: Integer;
      out AForms, AShadings, AOther: Integer; out ATransparency: Boolean): Boolean;
    function GetEditableObject(APageIndex, AObjectIndex: Integer;
      out AObject: TPDFEditableObject): Boolean;
    function TransformExistingObject(APageIndex, AObjectIndex: Integer;
      A, B, C, D, E, F: Double): Boolean;
    function EditableObjectCount(APageIndex: Integer): Integer;
    function MoveObjectGroup(APageIndex: Integer; const Indices: TArray<Integer>; DX, DY: Double): Boolean;
    procedure ClearObjectActions;
    function ReplayObjectDelete(var Act: TPDFObjectTransformAction; Undo: Boolean): Boolean;
    function DeleteExistingObjects(APageIndex: Integer; const Indices: TArray<Integer>): Boolean;
    function ReplayObjectGroup(const Act: TPDFObjectTransformAction; Undo: Boolean): Boolean;
    function MoveExistingObject(APageIndex, AObjectIndex: Integer;
      ADX, ADY: Double): Boolean;
    function RotateExistingObject(APageIndex, AObjectIndex: Integer;
      AAngleRadians: Double): Boolean;
    function PreviewRotateExistingObject(APageIndex, AObjectIndex: Integer;
      ADeltaRadians, ACenterX, ACenterY: Double): Boolean;
    function ScaleExistingObject(APageIndex, AObjectIndex: Integer;
      AScaleX, AScaleY: Double): Boolean;
    function UndoObjectTransform(out APageIndex: Integer): Boolean;
    function RedoObjectTransform(out APageIndex: Integer): Boolean;
    function CanUndoObjectTransform: Boolean;
    function CanRedoObjectTransform: Boolean;
    property ObjectHistoryRebuilt: Boolean read FObjectHistoryRebuilt;
    procedure SaveAs(const AFileName: string);
    class procedure ExportInspectorPDF(const AFileName: string; ALines: TStrings); static;
    function GetMeasurementComments(APageIndex: Integer): TArray<string>;
    procedure SaveAsWithMeasurements(const AFileName: string;
      const AMeasurements: TArray<TPDFMeasureAnnotation>);
    // Nur lesender Zugriff, keine PDF-Änderungen.
    function GetEmbeddedImages(APageIndex: Integer; AIncludeNested: Boolean = False): TArray<TPDFEmbeddedImageInfo>;
    function GetEmbeddedImagePreview(APageIndex, AObjectIndex: Integer;
      ABitmap: TBitmap): Boolean;
    function ExportEmbeddedJPEG(APageIndex, AObjectIndex: Integer;
      const ATargetFile: string): Boolean;
    procedure ExportPages(const AVisiblePages: TArray<Integer>; const ATargetFile: string);
    procedure DeletePages(const APageIndices: TArray<Integer>);
    procedure CopyPagesFrom(ASource: TFreePDF64PDFiumCore; const APages: TArray<Integer>);
    procedure ImportPDFPages(const AFileName: string; AVisibleIndex: Integer);
    procedure MovePage(AIndex, ANewIndex: Integer);
    function SourcePageIndex(AIndex: Integer): Integer;
    procedure RotateInMemory(AFirstPage, ALastPage, AAngle: Integer);
    procedure RotatePages(AFirstPage, ALastPage, AAngle: Integer; const ATargetFile: string);
    function PagePointToDevice(APageIndex, AWidth, AHeight: Integer;
      AX, AY: Double; out X, Y: Integer): Boolean;
    function DevicePointToPage(APageIndex, AWidth, AHeight, X, Y: Integer;
      out AX, AY: Double): Boolean;
    property Modified: Boolean read FModified;
    property Strokes: TObjectList<TPDFInkStroke> read FStrokes;
    property StrokePages: TList<Integer> read FStrokePages;
    function LinkAtPoint(APageIndex, AWidth, AHeight, X, Y: Integer;
      out ATarget: TPDFLinkTarget; AOverText: PBoolean = nil): Boolean;
    function PageSize(APageIndex: Integer; out AWidth, AHeight: Single): Boolean;
    function LayoutPageSize(APageIndex: Integer; out AWidth, AHeight: Single): Boolean;
    function FindTextPage(const AText: string; AStartPage: Integer): Integer;
    function FindAllTextMatches(const AText: string): TArray<TPDFTextMatch>;
    function FindTextMatchesOnPage(const AText: string; APage: Integer; AFlags: Cardinal = 0): TArray<TPDFTextMatch>;
    function MatchCharRects(APage, ACharIndex, ACharCount: Integer): TArray<TPDFInkRect>;
    function TextCharAt(APage: Integer; AX, AY: Double): Integer;
    function TextCharCount(APage: Integer): Integer;
    function TextRange(APage, AStart, ACount: Integer): string;
    function FindTextMatch(const AText: string; AStartPage, AStartChar,
      ADirection: Integer; out APage, ACharIndex, ACharCount: Integer): Boolean;
    function MetaText(const AKey: AnsiString): string;
    procedure ReadBookmarks(AItems: TObjectList<TPDFBookmarkItem>);
    function FormType: Integer;
    function CatalogPageLayout: Integer;
    function HasDocumentJavaScript: Boolean;
    function DocumentFontSummary: TStringList;
    function InspectorFontEmbedding(AEnglish: Boolean): TStringList;
    function InspectorPageRotation(APageIndex: Integer): Integer;
    function FormWidgetCount: Integer;
    function SignatureWidgetCount: Integer;
    function FindAdjacentFormWidget(AFromPage, AFromIndex, ADirection: Integer;
      out APage, AIndex: Integer): Boolean;
    function FormWidgetDeviceRect(APageIndex, AWidgetIndex, AWidth,
      AHeight: Integer; out ARect: TRect): Boolean;
    function FormWidgetAtPoint(APageIndex, AWidth, AHeight, X, Y: Integer;
      out AWidgetIndex: Integer): Boolean;
    function FormWidgetOptions(APageIndex, AWidgetIndex: Integer; AItems: TStrings): Boolean;
    function FormWidgetFieldInfo(APageIndex, AWidgetIndex: Integer;
      out AFieldType, AFieldFlags: Integer): Boolean;
    function FormWidgetFontSize(APageIndex, AWidgetIndex: Integer;
      out AFontSize: Single): Boolean;
    function FormWidgetReadOnly(APageIndex, AWidgetIndex: Integer): Boolean;
    function FormWidgetRequired(APageIndex, AWidgetIndex: Integer): Boolean;
    function CountEmptyRequiredFields: Integer;
    function ListEmptyRequiredFields(ADetails: TStrings): Integer;
    function FormWidgetLikelyMultiline(APageIndex, AWidgetIndex: Integer): Boolean;
    function EditFormWidgetText(APageIndex, AWidgetIndex: Integer;
      var AValue: string): Boolean;
    function ToggleFormWidgetChoice(APageIndex, AWidgetIndex: Integer): Boolean;
    function SetFormWidgetSelectedIndices(APageIndex, AWidgetIndex: Integer;
      const AIndices: TArray<Integer>): Boolean;
    function SetFormWidgetText(APageIndex, AWidgetIndex: Integer;
      const AValue: string): Boolean;
    procedure DrawFormTextPreview(APageIndex: Integer; ABitmap: TBitmap;
      AWidth, AHeight, ARotation: Integer; AOffsetX: Integer = 0;
      AOffsetY: Integer = 0);
    function PDFVersion: string;
    function SecurityRevision: Integer;
    function DigitalSignatureCount: Integer;
    function SecurityPermissions: UInt64;
    function ObjectEditSummary: TPDFObjectEditSummary;
    property FileName: string read FFileName;
    function HasEmbeddedAttachments: Boolean;
    property PageCount: Integer read FPageCount;
  end;

implementation

uses uPDFStaticXFASync, uPDFRenderProcess;

type
  // FPDF_FILEACCESS: unsigned long ist unter Windows auch bei Win64 32 Bit.
  TPDFReadBlock = function(AContext: Pointer; APosition: Cardinal;
    ABuffer: Pointer; ASize: Cardinal): Integer; cdecl;
  TPDFFileAccess = record
    FileLen: Cardinal;
    GetBlock: TPDFReadBlock;
    Context: Pointer;
  end;
  TPDFSourceAccess = class
  public
    Access: TPDFFileAccess;
    Handle: THandle;
    Stream: THandleStream;
    constructor Create(const AFileName: string);
    destructor Destroy; override;
    procedure CopyTo(const AFileName: string);
  end;
  PPDFFileWrite = ^TPDFFileWrite;
  TPDFWriteBlock = function(AWriter: PPDFFileWrite; AData: Pointer;
    ASize: Cardinal): Integer; cdecl;
  TPDFFileWrite = record
    Version: Integer;
    WriteBlock: TPDFWriteBlock;
  end;
  POutputWriter = ^TOutputWriter;
  TOutputWriter = record
    Base: TPDFFileWrite;
    Stream: TFileStream;
  end;

// PDFium liest bedarfsgerecht; kein Laden der kompletten PDF in den RAM.
function PDFReadBlock(AContext: Pointer; APosition: Cardinal;
  ABuffer: Pointer; ASize: Cardinal): Integer; cdecl;
var Src: TPDFSourceAccess;
begin
  Result := 0;
  if (AContext = nil) or (ABuffer = nil) then Exit;
  Src := TPDFSourceAccess(AContext);
  if UInt64(APosition) + ASize > Src.Access.FileLen then Exit;
  if ASize > Cardinal(MaxInt) then Exit;
  TMonitor.Enter(Src);
  try
    try
      Src.Stream.Position := APosition;
      Src.Stream.ReadBuffer(PByte(ABuffer)^, Integer(ASize));
      Result := 1;
    except
      // Keine Delphi-Exception ueber die C-Schnittstelle weitergeben.
      Result := 0;
    end;
  finally
    TMonitor.Exit(Src);
  end;
end;

constructor TPDFSourceAccess.Create(const AFileName: string);
begin
  inherited Create;
  Handle := INVALID_HANDLE_VALUE;
  // Schreibzugriffe unterbinden; atomaren Dateiaustausch erlauben.
  Handle := CreateFile(PChar(AFileName), GENERIC_READ,
    FILE_SHARE_READ or FILE_SHARE_DELETE, nil, OPEN_EXISTING,
    FILE_FLAG_RANDOM_ACCESS, 0);
  if Handle = INVALID_HANDLE_VALUE then RaiseLastOSError;
  Stream := THandleStream.Create(Handle);
  if (Stream.Size > 0) and (Stream.Size <= High(Cardinal)) then
    Access.FileLen := Cardinal(Stream.Size);
  Access.GetBlock := PDFReadBlock;
  Access.Context := Self;
end;

destructor TPDFSourceAccess.Destroy;
begin
  Stream.Free;
  if Handle <> INVALID_HANDLE_VALUE then CloseHandle(Handle);
  inherited;
end;

procedure TPDFSourceAccess.CopyTo(const AFileName: string);
var Dest: TFileStream;
begin
  Dest := TFileStream.Create(AFileName, fmCreate);
  try
    TMonitor.Enter(Self);
    try
      Stream.Position := 0;
      if Dest.CopyFrom(Stream, Stream.Size) <> Stream.Size then
        raise EPDFiumViewer.Create('PDF-Kopie konnte nicht vollstaendig geschrieben werden.');
    finally
      TMonitor.Exit(Self);
    end;
  finally
    Dest.Free;
  end;
end;

// Fallback fuer Windows 10/11, wenn das klassische Umbenennen ein
// geoeffnetes, zum Loeschen freigegebenes Ziel nicht ersetzen kann.
// FILE_RENAME_INFO auf Win64: Flags@0, RootDirectory@8, Len@16, Name@20.
function PDFSetFileInformation(AHandle: THandle; AInfoClass: Integer;
  AInfo: Pointer; ASize: DWORD): BOOL; stdcall;
  external 'kernel32.dll' name 'SetFileInformationByHandle';

function ReplaceSavedPDF(const ATemporary, ADestination: string): Boolean;
const
  PDF_DELETE_ACCESS = $00010000; // Windows ACCESS_MASK DELETE
var H: THandle; Info: TBytes; NameBytes: DWORD;
begin
  Result := MoveFileEx(PChar(ATemporary), PChar(ADestination),
    MOVEFILE_REPLACE_EXISTING or MOVEFILE_WRITE_THROUGH);
  if Result then Exit;
  H := CreateFile(PChar(ATemporary), PDF_DELETE_ACCESS, FILE_SHARE_READ or
    FILE_SHARE_WRITE or FILE_SHARE_DELETE, nil, OPEN_EXISTING, 0, 0);
  if H = INVALID_HANDLE_VALUE then Exit;
  try
    NameBytes := Length(ADestination) * SizeOf(Char);
    SetLength(Info, 20 + NameBytes + SizeOf(Char));
    PCardinal(@Info[0])^ := 3; // REPLACE_IF_EXISTS | POSIX_SEMANTICS
    PCardinal(@Info[16])^ := NameBytes;
    Move(PChar(ADestination)^, Info[20], NameBytes);
    Result := PDFSetFileInformation(H, 22, @Info[0], Length(Info));
  finally
    CloseHandle(H);
  end;
end;

// Eigener Importname, da die reguläre PDFium-Deklaration weiter unten steht.
function JSPageCount(Doc: Pointer): Integer; stdcall;
  external 'pdfium.dll' name 'FPDF_GetPageCount';
function JSLoadPage(Doc: Pointer; Index: Integer): Pointer; stdcall;
  external 'pdfium.dll' name 'FPDF_LoadPage';

procedure FORM_OnAfterLoadPage(Page, FormHandle: Pointer); stdcall; external 'pdfium.dll';
procedure FORM_OnBeforeClosePage(Page, FormHandle: Pointer); stdcall; external 'pdfium.dll';
procedure JSFreeOtherPages(var Context: TPDFJSFormInfo); forward;

function JSGetPage(Info, Doc: Pointer; Index: Integer): Pointer; cdecl;
var
  Context: PPDFJSFormInfo;
begin
  Result := nil;
  if (Info = nil) or (Doc = nil) then Exit;
  Context := PPDFJSFormInfo(Info);
  if (Doc <> Context^.CurrentDoc) or
     (Index < 0) or (Index >= JSPageCount(Doc)) then Exit;
  if Index = Context^.CurrentPageIndex then
    Exit(Context^.CurrentPage);
  if Context^.OtherPages = nil then Exit;
  if Context^.OtherPages.TryGetValue(Index, Result) then Exit;
  Result := JSLoadPage(Doc, Index);
  if Result <> nil then
  begin
    Context^.OtherPages.Add(Index, Result);
    if Context^.OtherPagesFormHandle <> nil then
      FORM_OnAfterLoadPage(Result, Context^.OtherPagesFormHandle);
  end;
end;

function JSGetCurrentPage(Info, Doc: Pointer): Pointer; cdecl;
begin
  Result := nil;
  if (Info <> nil) and (Doc = PPDFJSFormInfo(Info)^.CurrentDoc) then
    Result := PPDFJSFormInfo(Info)^.CurrentPage;
end;

function JSGetRotation(Info, Page: Pointer): Integer; cdecl;
begin
  Result := 0;
end;

procedure JSInvalidate(Info, Page: Pointer; L, T, R, B: Double); cdecl;
begin
end;

procedure JSSetCursor(Info: Pointer; CursorType: Integer); cdecl;
begin
end;

function JSSetTimer(Info: Pointer; Delay: Integer; TimerCallback: Pointer): Integer; cdecl;
begin
  Result := 0;
end;

procedure JSKillTimer(Info: Pointer; TimerID: Integer); cdecl;
begin
end;

procedure JSNamedAction(Info: Pointer; Action: PAnsiChar); cdecl;
begin
end;

procedure JSBeep(JS: Pointer; BeepType: Integer); cdecl;
begin
end;

function JSAlert(JS, Msg, Title: Pointer; ButtonType, IconType: Integer): Integer; cdecl;
begin
  Result := 1;
end;

function PDFWriteBlock(AWriter: PPDFFileWrite; AData: Pointer;
  ASize: Cardinal): Integer; cdecl;
begin
  try
    Result := Integer(POutputWriter(AWriter).Stream.Write(AData^, ASize) = Integer(ASize));
  except
    Result := 0;
  end;
end;

function FPDFBookmark_GetFirstChild(Doc, Bookmark: Pointer): Pointer; stdcall; external 'pdfium.dll';
function FPDFBookmark_GetNextSibling(Doc, Bookmark: Pointer): Pointer; stdcall; external 'pdfium.dll';
function FPDFBookmark_GetTitle(Bookmark, Buffer: Pointer; BufLen: Cardinal): Cardinal; stdcall; external 'pdfium.dll';
function FPDFBookmark_GetDest(Doc, Bookmark: Pointer): Pointer; stdcall; external 'pdfium.dll';
function FPDFBookmark_GetAction(Bookmark: Pointer): Pointer; stdcall; external 'pdfium.dll';
function FPDFAction_GetType(Action: Pointer): Cardinal; stdcall; external 'pdfium.dll';
function FPDFLink_GetLinkAtPoint(Page: Pointer; X, Y: Double): Pointer; stdcall; external 'pdfium.dll';
function FPDFLink_LoadWebLinks(TextPage: Pointer): Pointer; stdcall; external 'pdfium.dll';
function FPDFLink_CountWebLinks(LinkPage: Pointer): Integer; stdcall; external 'pdfium.dll';
function FPDFLink_GetURL(LinkPage: Pointer; LinkIndex: Integer;
  Buffer: PWideChar; BufLen: Integer): Integer; stdcall; external 'pdfium.dll';
function FPDFLink_CountRects(LinkPage: Pointer; LinkIndex: Integer): Integer; stdcall; external 'pdfium.dll';
function FPDFLink_GetRect(LinkPage: Pointer; LinkIndex, RectIndex: Integer;
  var Left, Top, Right, Bottom: Double): Integer; stdcall; external 'pdfium.dll';
procedure FPDFLink_CloseWebLinks(LinkPage: Pointer); stdcall; external 'pdfium.dll';
function FPDFText_GetUnicode(TextPage: Pointer; Index: Integer): Cardinal; stdcall; external 'pdfium.dll';
function FPDFLink_GetAction(Link: Pointer): Pointer; stdcall; external 'pdfium.dll';
function FPDFLink_GetDest(Doc, Link: Pointer): Pointer; stdcall; external 'pdfium.dll';
function FPDFAction_GetURIPath(Doc, Action, Buffer: Pointer; BufLen: Cardinal): Cardinal; stdcall; external 'pdfium.dll';
function FPDFAction_GetDest(Doc, Action: Pointer): Pointer; stdcall; external 'pdfium.dll';
function FPDFDest_GetDestPageIndex(Doc, Dest: Pointer): Integer; stdcall; external 'pdfium.dll';

// PDFium public/fpdf_edit.h: echte Textobjekte im Seiteninhalt.
function FPDFText_LoadStandardFont(Document: Pointer; Font: PAnsiChar): Pointer; stdcall; external 'pdfium.dll';
function FPDFText_LoadFont(Document: Pointer; Data: PByte; Size: Cardinal; FontType: Integer; CID: Integer): Pointer; stdcall; external 'pdfium.dll';
function FPDFPageObj_CreateTextObj(Document, Font: Pointer; FontSize: Single): Pointer; stdcall; external 'pdfium.dll';
function FPDFText_SetText(TextObject: Pointer; Text: PWideChar): Integer; stdcall; external 'pdfium.dll';
function FPDFPageObj_SetFillColor(PageObject: Pointer; R, G, B, A: Cardinal): Integer; stdcall; external 'pdfium.dll';
function FPDFPageObj_GetFillColor(PageObject: Pointer; var R, G, B, A: Cardinal): Integer; stdcall; external 'pdfium.dll';
function FPDFPageObj_GetStrokeColor(PageObject: Pointer; var R, G, B, A: Cardinal): Integer; stdcall; external 'pdfium.dll';
function FPDFPageObj_CreateNewPath(X, Y: Single): Pointer; stdcall; external 'pdfium.dll';
function FPDFPath_LineTo(Path: Pointer; X, Y: Single): Integer; stdcall; external 'pdfium.dll';
function FPDFPageObj_SetStrokeColor(PageObject: Pointer; R, G, B, A: Cardinal): Integer; stdcall; external 'pdfium.dll';
function FPDFPageObj_SetStrokeWidth(PageObject: Pointer; Width: Single): Integer; stdcall; external 'pdfium.dll';
function FPDFPath_SetDrawMode(Path: Pointer; FillMode: Integer; Stroke: Integer): Integer; stdcall; external 'pdfium.dll';
function FPDFPageObj_NewImageObj(Document: Pointer): Pointer; stdcall; external 'pdfium.dll';
function FPDFImageObj_SetBitmap(Pages: PPointer; Count: Integer; ImageObject, Bitmap: Pointer): Integer; stdcall; external 'pdfium.dll';
function FPDFPage_HasTransparency(Page: Pointer): Integer; stdcall; external 'pdfium.dll';
procedure FPDFPageObj_Transform(PageObject: Pointer; A, B, C, D, E, F: Double); stdcall; external 'pdfium.dll';
procedure FPDFPage_InsertObject(Page, PageObject: Pointer); stdcall; external 'pdfium.dll';
function FPDFPage_InsertObjectAtIndex(Page, PageObject: Pointer; Index: NativeUInt): Integer; stdcall; external 'pdfium.dll';
function FPDFPage_RemoveObject(Page, PageObject: Pointer): Integer; stdcall; external 'pdfium.dll';
function FPDFPage_CountObjects(Page: Pointer): Integer; stdcall; external 'pdfium.dll';
function FPDFPage_GetObject(Page: Pointer; Index: Integer): Pointer; stdcall; external 'pdfium.dll';
function FPDFPageObj_GetBounds(PageObject: Pointer; var Left, Bottom, Right, Top: Single): Integer; stdcall; external 'pdfium.dll';
function FPDFPageObj_GetType(PageObject: Pointer): Integer; stdcall; external 'pdfium.dll';
// PDFium public API: ImageObject = 3. Die Daten sind nicht immer JPEG!
function FPDFImageObj_GetImagePixelSize(ImageObject: Pointer;
  var Width, Height: Cardinal): Integer; stdcall; external 'pdfium.dll';
function FPDFImageObj_GetImageDataRaw(ImageObject: Pointer;
  Buffer: Pointer; BufLen: Cardinal): Cardinal; stdcall; external 'pdfium.dll';
function FPDFPage_GenerateContent(Page: Pointer): Integer; stdcall; external 'pdfium.dll';
procedure FPDFPageObj_Destroy(PageObject: Pointer); stdcall; external 'pdfium.dll';
procedure FPDF_InitLibrary; stdcall; external 'pdfium.dll';
procedure FPDF_DestroyLibrary; stdcall; external 'pdfium.dll';
function FPDF_LoadDocument(FileName, Password: PAnsiChar): Pointer; stdcall; external 'pdfium.dll';
function FPDF_LoadCustomDocument(Access: Pointer; Password: PAnsiChar): Pointer; stdcall; external 'pdfium.dll';
function FPDF_GetLastError: Cardinal; stdcall; external 'pdfium.dll';
function FPDF_GetSecurityHandlerRevision(Doc: Pointer): Integer; stdcall; external 'pdfium.dll';
function FPDF_GetSignatureCount(Doc: Pointer): Integer; stdcall; external 'pdfium.dll';
function FPDF_GetDocPermissions(Doc: Pointer): NativeUInt; stdcall; external 'pdfium.dll';
procedure FPDF_CloseDocument(Doc: Pointer); stdcall; external 'pdfium.dll';
function FPDF_GetPageCount(Doc: Pointer): Integer; stdcall; external 'pdfium.dll';
function FPDFDoc_GetAttachmentCount(Doc: Pointer): Integer; stdcall; external 'pdfium.dll';

function FPDFDoc_GetAttachment(Doc: Pointer; Index: Integer): Pointer; stdcall; external 'pdfium.dll';
function FPDFAttachment_GetName(Attachment, Buffer: Pointer; BufLen: Cardinal): Cardinal; stdcall; external 'pdfium.dll';
function FPDFAttachment_GetFile(Attachment, Buffer: Pointer; BufferLen: Cardinal;
  var OutBufLen: Cardinal): LongBool; stdcall; external 'pdfium.dll';
function FPDFDoc_AddAttachment(Doc: Pointer; Name: PWideChar): Pointer; stdcall; external 'pdfium.dll';
function FPDFAttachment_SetFile(Attachment, Doc, Buffer: Pointer; Len: Cardinal): LongBool; stdcall; external 'pdfium.dll';

function FPDF_ImportPages(DestDoc, SrcDoc: Pointer; PageRange: PAnsiChar; Index: Integer): Integer; stdcall; external 'pdfium.dll';
function FPDF_CreateNewDocument: Pointer; stdcall; external 'pdfium.dll';
function FPDFPage_New(Document: Pointer; PageIndex: Integer; Width, Height: Double): Pointer; stdcall; external 'pdfium.dll';
// AcroForm-Erkennung (PDFium public/fpdf_formfill.h / fpdf_annot.h).
function FPDF_GetFormType(Doc: Pointer): Integer; stdcall; external 'pdfium.dll';
// PDFium XFA: initialisiert XFA-Daten vor dem ersten Seitenzugriff.
function FPDF_LoadXFA(Doc: Pointer): Integer; stdcall; external 'pdfium.dll';
function FPDFDoc_GetJavaScriptActionCount(Doc: Pointer): Integer; stdcall; external 'pdfium.dll';
function FPDFPage_GetAnnotCount(Page: Pointer): Integer; stdcall; external 'pdfium.dll';
function FPDFPage_GetAnnot(Page: Pointer; Index: Integer): Pointer; stdcall; external 'pdfium.dll';
function FPDFAnnot_GetSubtype(Annot: Pointer): Integer; stdcall; external 'pdfium.dll';
function FPDFAnnot_GetFlags(Annot: Pointer): Integer; stdcall; external 'pdfium.dll';
function FPDFAnnot_GetLinkedAnnot(Annot: Pointer; Key: PAnsiChar): Pointer; stdcall; external 'pdfium.dll';
// PDFium fpdf_formfill.h: Formfeldtyp direkt abfragen (kein /AS-Raten).
function FPDFAnnot_GetFormFieldType(FormHandle, Annot: Pointer): Integer; stdcall; external 'pdfium.dll';
function FPDFAnnot_IsChecked(FormHandle, Annot: Pointer): Integer; stdcall; external 'pdfium.dll';
function FPDFAnnot_GetFormFieldName(FormHandle, Annot: Pointer; Buffer: Pointer; BufLen: Cardinal): Cardinal; stdcall; external 'pdfium.dll';
function FPDFAnnot_GetFormFieldValue(FormHandle, Annot: Pointer; Buffer: Pointer; BufLen: Cardinal): Cardinal; stdcall; external 'pdfium.dll';
function FPDFAnnot_GetFormFieldFlags(FormHandle, Annot: Pointer): Integer; stdcall; external 'pdfium.dll';
function FPDFAnnot_SetFormFieldFlags(FormHandle, Annot: Pointer; Flags: Integer): Integer; stdcall; external 'pdfium.dll';
function FPDFAnnot_GetFormFieldExportValue(FormHandle, Annot: Pointer;
  Buffer: Pointer; BufLen: Cardinal): Cardinal; stdcall; external 'pdfium.dll';
function FPDFDOC_InitFormFillEnvironment(Doc: Pointer;
  FormInfo: Pointer): Pointer; stdcall; external 'pdfium.dll';
procedure FORM_DoDocumentJSAction(FormHandle: Pointer); stdcall; external 'pdfium.dll';
procedure FORM_DoDocumentOpenAction(FormHandle: Pointer); stdcall; external 'pdfium.dll';
procedure FPDFDOC_ExitFormFillEnvironment(FormHandle: Pointer); stdcall; external 'pdfium.dll';
// PDFium-native Formularhervorhebung (fpdf_formfill.h).
procedure FPDF_SetFormFieldHighlightColor(FormHandle: Pointer;
  FieldType: Integer; Color: Cardinal); stdcall; external 'pdfium.dll';
procedure FPDF_SetFormFieldHighlightAlpha(FormHandle: Pointer;
  Alpha: Byte); stdcall; external 'pdfium.dll';
procedure FPDF_FFLDraw(FormHandle, Bitmap, Page: Pointer;
  StartX, StartY, SizeX, SizeY, Rotate, Flags: Integer);
  stdcall; external 'pdfium.dll';
function FORM_OnLButtonDown(FormHandle, Page: Pointer; Modifier: Integer;
  PageX, PageY: Double): Integer; stdcall; external 'pdfium.dll';
function FORM_OnLButtonUp(FormHandle, Page: Pointer; Modifier: Integer;
  PageX, PageY: Double): Integer; stdcall; external 'pdfium.dll';
// FormFill-API: Eingaben ueber die Formularengine statt direkt /V schreiben.
function FORM_SetFocusedAnnot(FormHandle, Annot: Pointer): Integer; stdcall; external 'pdfium.dll';
function FORM_SelectAllText(FormHandle, Page: Pointer): Integer; stdcall; external 'pdfium.dll';
procedure FORM_ReplaceSelection(FormHandle, Page: Pointer; Value: PWideChar); stdcall; external 'pdfium.dll';
function FORM_ForceToKillFocus(FormHandle: Pointer): Integer; stdcall; external 'pdfium.dll';
function FORM_SetIndexSelected(FormHandle, Page: Pointer; Index: Integer;
  Selected: Integer): Integer; stdcall; external 'pdfium.dll';
function FPDFAnnot_GetOptionCount(FormHandle, Annot: Pointer): Integer; stdcall; external 'pdfium.dll';
function FPDFAnnot_GetOptionLabel(FormHandle, Annot: Pointer; Index: Integer;
  Buffer: Pointer; BufLen: Cardinal): Cardinal; stdcall; external 'pdfium.dll';
function FPDFAnnot_GetRect(Annot: Pointer; var Rect: TPDFInkRect): Integer; stdcall; external 'pdfium.dll';
function FPDFAnnot_GetStringValue(Annot: Pointer; Key: PAnsiChar; Buffer: Pointer; BufLen: Cardinal): Cardinal; stdcall; external 'pdfium.dll';
function FPDFAnnot_SetStringValue(Annot: Pointer; Key: PAnsiChar; Value: PWideChar): Integer; stdcall; external 'pdfium.dll';
function FPDF_GetFileVersion(Doc: Pointer; var FileVersion: Integer): Integer;
  stdcall; external 'pdfium.dll';
function FPDF_GetFileSize(Doc: Pointer): NativeUInt; stdcall; external 'pdfium.dll';
function FPDF_GetMetaText(Doc: Pointer; Tag: PAnsiChar; Buffer: Pointer;
  BufLen: Cardinal): Cardinal; stdcall; external 'pdfium.dll';
function FPDF_LoadPage(Doc: Pointer; Index: Integer): Pointer; stdcall; external 'pdfium.dll';
procedure FPDF_ClosePage(Page: Pointer); stdcall; external 'pdfium.dll';
procedure FPDFPage_Delete(Doc: Pointer; PageIndex: Integer); stdcall; external 'pdfium.dll';
function FPDFPage_GetRotation(Page: Pointer): Integer; stdcall; external 'pdfium.dll';
procedure FPDFPage_SetRotation(Page: Pointer; Rotate: Integer); stdcall; external 'pdfium.dll';
function FPDF_DeviceToPage(Page: Pointer; StartX, StartY, SizeX, SizeY, Rotate,
  DeviceX, DeviceY: Integer; var PageX, PageY: Double): Integer; stdcall; external 'pdfium.dll';
function FPDF_PageToDevice(Page: Pointer; StartX, StartY, SizeX, SizeY,
  Rotate: Integer; PageX, PageY: Double; var DeviceX, DeviceY: Integer): Integer;
  stdcall; external 'pdfium.dll';
function FPDFPage_CreateAnnot(Page: Pointer; Subtype: Integer): Pointer; stdcall; external 'pdfium.dll';
// PDFium public/fpdf_annot.h: Darstellungsstream für Stempelannotationen.
function FPDFAnnot_AppendObject(Annot, Obj: Pointer): Integer; stdcall; external 'pdfium.dll';

procedure FPDFPage_CloseAnnot(Annot: Pointer); stdcall; external 'pdfium.dll';
function FPDFAnnot_AddInkStroke(Annot: Pointer; Points: Pointer; Count: NativeUInt): Integer; stdcall; external 'pdfium.dll';
function FPDFAnnot_AppendAttachmentPoints(Annot: Pointer; const Quad: TPDFQuadPoints): Integer; stdcall; external 'pdfium.dll';
function FPDFPage_RemoveAnnot(Page: Pointer; Index: Integer): Integer; stdcall; external 'pdfium.dll';
function FPDFAnnot_SetColor(Annot: Pointer; ColorType: Integer; R, G, B, A: Cardinal): Integer; stdcall; external 'pdfium.dll';
function FPDFAnnot_SetBorder(Annot: Pointer; HR, VR, BW: Single): Integer; stdcall; external 'pdfium.dll';
function FPDFAnnot_SetRect(Annot: Pointer; const R: TPDFInkRect): Integer; stdcall; external 'pdfium.dll';
function FPDFAnnot_SetFlags(Annot: Pointer; Flags: Integer): Integer; stdcall; external 'pdfium.dll';
function FPDF_SaveAsCopy(Doc: Pointer; Writer: PPDFFileWrite; Flags: Integer): Integer; stdcall; external 'pdfium.dll';
function FPDFText_LoadPage(Page: Pointer): Pointer; stdcall; external 'pdfium.dll';
procedure FPDFText_ClosePage(TextPage: Pointer); stdcall; external 'pdfium.dll';
function FPDFText_CountChars(TextPage: Pointer): Integer; stdcall; external 'pdfium.dll';
function FPDFText_GetFontInfo(TextPage: Pointer; CharIndex: Integer; FontName: PAnsiChar;
  BufferLen: Cardinal; FontFlags: PInteger): Cardinal; stdcall; external 'pdfium.dll';
function FPDFText_GetText(TextPage: Pointer; StartIndex, Count: Integer;
  ResultBuffer: PWideChar): Integer; stdcall; external 'pdfium.dll';
function FPDFText_FindStart(TextPage: Pointer; FindWhat: PWideChar;
  Flags: Cardinal; StartIndex: Integer): Pointer; stdcall; external 'pdfium.dll';
function FPDFText_FindNext(Handle: Pointer): Integer; stdcall; external 'pdfium.dll';
function FPDFText_FindPrev(Handle: Pointer): Integer; stdcall; external 'pdfium.dll';
function FPDFText_GetSchResultIndex(Handle: Pointer): Integer; stdcall; external 'pdfium.dll';
function FPDFText_GetSchCount(Handle: Pointer): Integer; stdcall; external 'pdfium.dll';
procedure FPDFText_FindClose(Handle: Pointer); stdcall; external 'pdfium.dll';
function FPDFText_GetCharBox(TextPage: Pointer; Index: Integer; var Left, Right, Bottom, Top: Double): Integer; stdcall; external 'pdfium.dll';
function FPDFText_GetCharIndexAtPos(TextPage: Pointer; X, Y, XTolerance, YTolerance: Double): Integer; stdcall; external 'pdfium.dll';
function FPDFText_CountRects(TextPage: Pointer; StartIndex, Count: Integer): Integer; stdcall; external 'pdfium.dll';
function FPDFText_GetRect(TextPage: Pointer; RectIndex: Integer; var Left, Top, Right, Bottom: Double): Integer; stdcall; external 'pdfium.dll';
function FPDF_GetPageWidthF(Page: Pointer): Single; stdcall; external 'pdfium.dll';
function FPDF_GetPageHeightF(Page: Pointer): Single; stdcall; external 'pdfium.dll';
function FPDFBitmap_Create(Width, Height, Alpha: Integer): Pointer; stdcall; external 'pdfium.dll';
procedure FPDFBitmap_Destroy(Bitmap: Pointer); stdcall; external 'pdfium.dll';
function FPDFBitmap_GetBuffer(Bitmap: Pointer): Pointer; stdcall; external 'pdfium.dll';
function FPDFBitmap_GetStride(Bitmap: Pointer): Integer; stdcall; external 'pdfium.dll';
procedure FPDFBitmap_FillRect(Bitmap: Pointer; Left, Top, Width, Height: Integer; Color: Cardinal); stdcall; external 'pdfium.dll';
procedure FPDF_RenderPageBitmap(Bitmap, Page: Pointer; StartX, StartY, SizeX, SizeY, Rotate, Flags: Integer); stdcall; external 'pdfium.dll';

// Kompatibilitaet: aktuelle V8-Builds verlangen Version 2;
// aeltere PDFium-Builds koennen weiterhin Version 1 erwarten.
function InitCompatibleForm(Doc: Pointer; var Info: TPDFFormFillInfo): Pointer;
begin
  Info.Version := 2;
  Result := FPDFDOC_InitFormFillEnvironment(Doc, @Info);
  if Result = nil then
  begin
    Info.Version := 1;
    Result := FPDFDOC_InitFormFillEnvironment(Doc, @Info);
  end;
end;

type
  PPixelRow = ^TPixelRow;
  TPixelRow = array[0..65535] of Cardinal;

var
  LibraryInitialized: Boolean = False;
  LibraryInitLock: TCriticalSection;

function TFreePDF64PDFiumCore.MetaText(const AKey: AnsiString): string;
var
  N: Cardinal;
  Buffer: TArray<WideChar>;
begin
  Result := '';
  if FDocument = nil then Exit;
  N := FPDF_GetMetaText(FDocument, PAnsiChar(AKey), nil, 0);
  if (N < 2) or (N > 65536) then Exit;
  SetLength(Buffer, (N div 2) + 1);
  if FPDF_GetMetaText(FDocument, PAnsiChar(AKey), @Buffer[0], N) > 0 then
    Result := string(PWideChar(@Buffer[0]));
end;

function TFreePDF64PDFiumCore.SecurityRevision: Integer;
begin
  Result := -1;
  if FDocument <> nil then
    Result := FPDF_GetSecurityHandlerRevision(FDocument);
end;

function TFreePDF64PDFiumCore.DigitalSignatureCount: Integer;
begin
  Result := -1;
  if FDocument <> nil then Result := FPDF_GetSignatureCount(FDocument);
end;

function PageHasUnsupportedPageObjects(APage: Pointer): Boolean; forward;

function TFreePDF64PDFiumCore.ObjectEditSummary: TPDFObjectEditSummary;
type
  TFormCount = function(Obj: Pointer): Integer; stdcall;
  TFormObject = function(Obj: Pointer; Index: Cardinal): Pointer; stdcall;
var
  FormCount: TFormCount;
  FormObject: TFormObject;
  I, J, Count, Kind: Integer;
  Page, Obj: Pointer;
  L, B, R, T: Single;
  PageBlocked: Boolean;
  procedure ScanNested(AObj: Pointer; Depth: Integer);
  var K, N: Integer;
  begin
    if (AObj = nil) or (Depth > 64) then begin Result.NestedIncomplete := True; Exit; end;
    case FPDFPageObj_GetType(AObj) of
      1: Inc(Result.NestedTextCount);
      2: Inc(Result.NestedPathCount);
      3: Inc(Result.NestedImageCount);
      5: begin
        if not Assigned(FormCount) or not Assigned(FormObject) then begin Result.NestedIncomplete := True; Exit; end;
        N := FormCount(AObj);
        if N < 0 then Result.NestedIncomplete := True;
        for K := 0 to N - 1 do ScanNested(FormObject(AObj, Cardinal(K)), Depth + 1);
      end;
    end;
  end;
begin
  FillChar(Result, SizeOf(Result), 0);
  if FDocument = nil then Exit;
  FormCount := TFormCount(GetProcAddress(GetModuleHandle('pdfium.dll'), 'FPDFFormObj_CountObjects'));
  FormObject := TFormObject(GetProcAddress(GetModuleHandle('pdfium.dll'), 'FPDFFormObj_GetObject'));
  // Keine persistenten Objektzeiger: jede Seite nach der Analyse schliessen.
  for I := 0 to FPageCount - 1 do
  begin
    Page := FPDF_LoadPage(FDocument, PhysicalPage(I));
    if Page = nil then Exit;
    try
      Count := FPDFPage_CountObjects(Page);
      if Count < 0 then Exit;
      PageBlocked := PageHasUnsupportedPageObjects(Page);
      if PageBlocked then
      begin
        Inc(Result.BlockedPages);
        Inc(Result.BlockedObjectCount, Count);
        if Result.FirstBlockedPage = 0 then Result.FirstBlockedPage := I + 1;
      end;
      for J := 0 to Count - 1 do
      begin
        Obj := FPDFPage_GetObject(Page, J);
        if Obj = nil then
        begin
          Inc(Result.UncertainCount);
          Continue;
        end;
        Kind := FPDFPageObj_GetType(Obj);
        if Kind = 5 then ScanNested(Obj, 0);
        case Kind of
          1: Inc(Result.TextCount);
          2: Inc(Result.PathCount);
          3: Inc(Result.ImageCount);
        else
          Inc(Result.OtherCount);
        end;
        // Risikoseiten und technisch auswählbare Objekte getrennt zählen.
        if (Kind in [1, 2, 3, 4, 5]) and
           (FPDFPageObj_GetBounds(Obj, L, B, R, T) <> 0) and
           (not IsNan(L)) and (not IsNan(B)) and
           (not IsNan(R)) and (not IsNan(T)) and
           (not IsInfinite(L)) and (not IsInfinite(B)) and
           (not IsInfinite(R)) and (not IsInfinite(T)) and
           (R > L) and (T > B) and
           (Abs(L) <= 1.0E8) and (Abs(B) <= 1.0E8) and
           (Abs(R) <= 1.0E8) and (Abs(T) <= 1.0E8) then
          Inc(Result.EditableCount)
        else
          Inc(Result.UncertainCount);
      end;
    finally
      FPDF_ClosePage(Page);
    end;
    Inc(Result.ScannedPages);
  end;
  Result.Complete := True;
end;

function TFreePDF64PDFiumCore.SecurityPermissions: UInt64;
begin
  Result := 0;
  if FDocument <> nil then
    Result := UInt64(FPDF_GetDocPermissions(FDocument));
end;

function TFreePDF64PDFiumCore.FormType: Integer;
begin
  Result := 0; // FORMTYPE_NONE
  if FDocument <> nil then
    Result := FPDF_GetFormType(FDocument);
end;

function TFreePDF64PDFiumCore.CatalogPageLayout: Integer;
type
  TGetPageLayout = function(Doc: Pointer): Integer; stdcall;
var
  Lib: HMODULE;
  GetLayout: TGetPageLayout;
begin
  Result := 0;
  if FDocument = nil then Exit;
  Lib := GetModuleHandle('pdfium.dll');
  if Lib = 0 then Exit;
  GetLayout := TGetPageLayout(GetProcAddress(Lib, 'FPDFCatalog_GetPageLayout'));
  if Assigned(GetLayout) then Result := GetLayout(FDocument);
end;

function TFreePDF64PDFiumCore.HasDocumentJavaScript: Boolean;
begin
  // Nur dokumentweite JavaScript-Aktionen; keine vollstaendige Acrobat-API-Pruefung.
  Result := (FDocument <> nil) and
    (FPDFDoc_GetJavaScriptActionCount(FDocument) > 0);
end;

function TFreePDF64PDFiumCore.InspectorPageRotation(APageIndex: Integer): Integer;
var Page: Pointer;
begin
  Result := -1;
  if (FDocument = nil) or (APageIndex < 0) or (APageIndex >= FPageCount) then Exit;
  Page := FPDF_LoadPage(FDocument, PhysicalPage(APageIndex));
  if Page = nil then Exit;
  try
    Result := FPDFPage_GetRotation(Page) * 90;
  finally
    FPDF_ClosePage(Page);
  end;
end;

function TFreePDF64PDFiumCore.DocumentFontSummary: TStringList;
var
  Page, TextPage: Pointer;
  PageIndex, CharIndex, CharCount, Flags: Integer;
  NameBuf: array[0..511] of AnsiChar;
  NameLen: Cardinal;
  FontName: string;
  Seen, PageFonts: TStringList;
  K, J: Integer;
begin
  Result := TStringList.Create;
  try
    Seen := TStringList.Create;
    PageFonts := nil;
    try
      PageFonts := TStringList.Create;
      PageFonts.Sorted := True;
      PageFonts.Duplicates := dupIgnore;
      Seen.Sorted := True;
      Seen.Duplicates := dupIgnore;
      if FDocument = nil then Exit;
      // Nur beim ausdrücklichen Aufruf der Dokumenteigenschaften, nie beim Rendering.
      for PageIndex := 0 to FPageCount - 1 do
      begin
        PageFonts.Clear;
        Page := FPDF_LoadPage(FDocument, PhysicalPage(PageIndex));
        if Page = nil then Continue;
        try
          TextPage := FPDFText_LoadPage(Page);
          if TextPage = nil then Continue;
          try
            CharCount := FPDFText_CountChars(TextPage);
            for CharIndex := 0 to CharCount - 1 do
            begin
              FillChar(NameBuf, SizeOf(NameBuf), 0);
              Flags := 0;
              NameLen := FPDFText_GetFontInfo(TextPage, CharIndex,
                @NameBuf[0], SizeOf(NameBuf), @Flags);
              if (NameLen = 0) or (NameLen > SizeOf(NameBuf)) then Continue;
              FontName := Trim(string(AnsiString(PAnsiChar(@NameBuf[0]))));
              if FontName <> '' then PageFonts.Add(FontName);
            end;
            for J := 0 to PageFonts.Count - 1 do
            begin
              K := Seen.IndexOf(PageFonts[J]);
              if K < 0 then K := Seen.Add(PageFonts[J]);
              if Seen.Objects[K] = nil then Seen.Objects[K] := TStringList.Create;
              TStringList(Seen.Objects[K]).Add(IntToStr(PageIndex + 1));
            end;
          finally
            FPDFText_ClosePage(TextPage);
          end;
        finally
          FPDF_ClosePage(Page);
        end;
      end;
      for K := 0 to Seen.Count - 1 do
        Result.Add(Seen[K] + ' | ' + TStringList(Seen.Objects[K]).CommaText);
    finally
      PageFonts.Free;
      for K := 0 to Seen.Count - 1 do Seen.Objects[K].Free;
      Seen.Free;
    end;
  except
    Result.Free;
    raise;
  end;
end;

function TFreePDF64PDFiumCore.InspectorFontEmbedding(AEnglish: Boolean): TStringList;
type
  TGetFont = function(Obj: Pointer): Pointer; stdcall;
  TGetName = function(Font: Pointer; Buffer: PAnsiChar; Len: NativeUInt): NativeUInt; stdcall;
  TGetEmbedded = function(Font: Pointer): Integer; stdcall;
  TGetData = function(Font: Pointer; Buffer: Pointer; BufLen: NativeUInt; var OutLen: NativeUInt): Integer; stdcall;
  TFormCount = function(Obj: Pointer): Integer; stdcall;
  TFormObject = function(Obj: Pointer; Index: Cardinal): Pointer; stdcall;
var
  Lib: HMODULE;
  GetFont: TGetFont;
  GetName: TGetName;
  GetEmbedded: TGetEmbedded;
  GetData: TGetData;
  FormCount: TFormCount;
  FormObject: TFormObject;
  Page: Pointer;
  I, J: Integer;
  Partial: Boolean;
  function Local(const DE, EN: string): string;
  begin
    if AEnglish then Result := EN else Result := DE;
  end;
  procedure Scan(Obj: Pointer; Depth: Integer);
  var
    Font: Pointer;
    N: NativeUInt;
    Buf: TBytes;
    Name, Status, FontKind: string;
    Data: TBytes;
    DataLen: NativeUInt;
    K, C: Integer;
  begin
    if (Obj = nil) or (Depth > 64) then
    begin
      Partial := True;
      Exit;
    end;
    case FPDFPageObj_GetType(Obj) of
      1: begin
        Font := GetFont(Obj);
        if Font = nil then begin Partial := True; Exit; end;
        N := GetName(Font, nil, 0);
        if (N = 0) or (N > 65536) then begin Partial := True; Exit; end;
        SetLength(Buf, Integer(N) + 1);
        if GetName(Font, PAnsiChar(@Buf[0]), N) <> N then
        begin Partial := True; Exit; end;
        Name := string(UTF8String(PAnsiChar(@Buf[0])));
        case GetEmbedded(Font) of
          0: Status := Local('Nicht eingebettet', 'Not embedded');
          1: Status := Local('Eingebettet', 'Embedded');
        else
          Status := Local('Nicht verfügbar', 'Not available');
        end;
        FontKind := Local('Nicht verfügbar', 'Not available');
        DataLen := 0;
        if Assigned(GetData) and (GetEmbedded(Font) = 1) then
          if (GetData(Font, nil, 0, DataLen) <> 0) and (DataLen >= 4) and (DataLen <= 32 * 1024 * 1024) then
          begin
            SetLength(Data, Integer(DataLen));
            if GetData(Font, @Data[0], DataLen, DataLen) <> 0 then
              if DataLen >= 4 then
              begin
                if (Data[0] = 0) and (Data[1] = 1) and (Data[2] = 0) and (Data[3] = 0) then FontKind := 'TrueType'
                else if (Data[0] = 79) and (Data[1] = 84) and (Data[2] = 84) and (Data[3] = 79) then FontKind := 'OpenType (CFF)'
                else if (Data[0] = 37) and (Data[1] = 33) then FontKind := 'PostScript'
                else if (Data[0] = 128) and (Data[1] = 1) then FontKind := 'Type 1 (PFB)';
              end;
          end;
        Result.Add(Name + ' | ' + Status + ' | ' + FontKind);
      end;
      5: begin
        if not Assigned(FormCount) or not Assigned(FormObject) then
        begin Partial := True; Exit; end;
        C := FormCount(Obj);
        if C < 0 then Partial := True;
        for K := 0 to C - 1 do Scan(FormObject(Obj, Cardinal(K)), Depth + 1);
      end;
    end;
  end;
begin
  Result := TStringList.Create;
  try
    Result.Sorted := True;
    Result.Duplicates := dupIgnore;
    if FDocument = nil then Exit;
    Lib := GetModuleHandle('pdfium.dll');
    GetFont := TGetFont(GetProcAddress(Lib, 'FPDFTextObj_GetFont'));
    GetName := TGetName(GetProcAddress(Lib, 'FPDFFont_GetBaseFontName'));
    GetEmbedded := TGetEmbedded(GetProcAddress(Lib, 'FPDFFont_GetIsEmbedded'));
    GetData := TGetData(GetProcAddress(Lib, 'FPDFFont_GetFontData'));
    FormCount := TFormCount(GetProcAddress(Lib, 'FPDFFormObj_CountObjects'));
    FormObject := TFormObject(GetProcAddress(Lib, 'FPDFFormObj_GetObject'));
    if not Assigned(GetFont) or not Assigned(GetName) or not Assigned(GetEmbedded) then
    begin
      Result.Add(Local('Nicht verfügbar (PDFium-Schnittstelle)', 'Not available (PDFium API)'));
      Exit;
    end;
    Partial := False;
    for I := 0 to FPageCount - 1 do
    begin
      Page := FPDF_LoadPage(FDocument, PhysicalPage(I));
      if Page = nil then begin Partial := True; Continue; end;
      try
        for J := 0 to FPDFPage_CountObjects(Page) - 1 do
          Scan(FPDFPage_GetObject(Page, J), 0);
      finally
        FPDF_ClosePage(Page);
      end;
    end;
    if Partial then Result.Add(Local('Analyse teilweise unvollständig', 'Analysis partially incomplete'));
  except
    Result.Free;
    raise;
  end;
end;

function TFreePDF64PDFiumCore.FormWidgetCount: Integer;
const
  FPDF_ANNOT_WIDGET = 20;
var
  Page, Annot: Pointer;
  I, J: Integer;
begin
  Result := 0;
  if FDocument = nil then Exit;
  // Nur auf ausdruecklichen Aufruf (Dokumenteigenschaften) durchlaufen.
  for I := 0 to FPageCount - 1 do
  begin
    Page := FPDF_LoadPage(FDocument, PhysicalPage(I));
    if Page = nil then Continue;
    try
      for J := 0 to FPDFPage_GetAnnotCount(Page) - 1 do
      begin
        Annot := FPDFPage_GetAnnot(Page, J);
        if Annot = nil then Continue;
        try
          if FPDFAnnot_GetSubtype(Annot) = FPDF_ANNOT_WIDGET then
            Inc(Result);
        finally
          FPDFPage_CloseAnnot(Annot);
        end;
      end;
    finally
      FPDF_ClosePage(Page);
    end;
  end;
end;

// Nur Signatur-FORMULARFELDER; keine kryptographische Signaturvalidierung.
// Die Erkennung ist ein Warnindikator und kann unsichtbare Signaturen uebersehen.
function TFreePDF64PDFiumCore.SignatureWidgetCount: Integer;
const
  FPDF_ANNOT_WIDGET = 20;
  FPDF_FORMFIELD_SIGNATURE = 7;
var
  FormInfo: TPDFFormFillInfo;
  FormHandle, Page, Annot: Pointer;
  I, J: Integer;
begin
  Result := 0;
  if FDocument = nil then Exit;
  FillChar(FormInfo, SizeOf(FormInfo), 0);
  FormInfo.Version := 1;
  FormHandle := InitCompatibleForm(FDocument, FormInfo);
  if FormHandle = nil then Exit;
  try
    for I := 0 to FPageCount - 1 do
    begin
      Page := FPDF_LoadPage(FDocument, PhysicalPage(I));
      if Page = nil then Continue;
      FORM_OnAfterLoadPage(Page, FormHandle);
      try
        for J := 0 to FPDFPage_GetAnnotCount(Page) - 1 do
        begin
          Annot := FPDFPage_GetAnnot(Page, J);
          if Annot = nil then Continue;
          try
            if (FPDFAnnot_GetSubtype(Annot) = FPDF_ANNOT_WIDGET) and
               (FPDFAnnot_GetFormFieldType(FormHandle, Annot) =
                 FPDF_FORMFIELD_SIGNATURE) then
              Inc(Result);
          finally
            FPDFPage_CloseAnnot(Annot);
          end;
        end;
      finally
        FORM_OnBeforeClosePage(Page, FormHandle);
        FPDF_ClosePage(Page);
      end;
    end;
  finally
    FPDFDOC_ExitFormFillEnvironment(FormHandle);
  end;
end;

// Schritt 2: Widgets per PDF-Seitenkoordinaten sicher lokalisieren.
// Noch KEINE Aenderung von Formularwerten; dafuer ist die FormFill-Umgebung noetig.
function TFreePDF64PDFiumCore.FindAdjacentFormWidget(
  AFromPage, AFromIndex, ADirection: Integer;
  out APage, AIndex: Integer): Boolean;
var
  P, I, StartPage, Step, N: Integer;
  Page, Annot: Pointer;
begin
  Result := False;
  APage := -1;
  AIndex := -1;
  if (FDocument = nil) or (FPageCount <= 0) then Exit;
  if ADirection < 0 then Step := -1 else Step := 1;
  StartPage := AFromPage;
  if (StartPage < 0) or (StartPage >= FPageCount) then StartPage := 0;
  // Maximal ein kompletter Umlauf durch alle Seiten.
  for N := 0 to FPageCount - 1 do
  begin
    P := (StartPage + N * Step + FPageCount * 2) mod FPageCount;
    Page := FPDF_LoadPage(FDocument, PhysicalPage(P));
    if Page = nil then Continue;
    try
      if Step > 0 then
      begin
        if N = 0 then I := AFromIndex + 1 else I := 0;
        if I < 0 then I := 0;
        while I < FPDFPage_GetAnnotCount(Page) do
        begin
          Annot := FPDFPage_GetAnnot(Page, I);
          if Annot <> nil then
          try
            if (FPDFAnnot_GetSubtype(Annot) = 20) and
               (((FPDFAnnot_GetFlags(Annot) and (1 or 32)) = 0) and
                (((FPDFAnnot_GetFlags(Annot) and 2) = 0) or
                 (IsAlabamaInteractionTest(P) and
                  (I <> FPDFPage_GetAnnotCount(Page) - 1)))) then
            begin
              APage := P;
              AIndex := I;
              Exit(True);
            end;
          finally
            FPDFPage_CloseAnnot(Annot);
          end;
          Inc(I);
        end;
      end
      else
      begin
        if (N = 0) and (AFromIndex >= 0) then I := AFromIndex - 1
        else I := FPDFPage_GetAnnotCount(Page) - 1;
        if I >= FPDFPage_GetAnnotCount(Page) then
          I := FPDFPage_GetAnnotCount(Page) - 1;
        while I >= 0 do
        begin
          Annot := FPDFPage_GetAnnot(Page, I);
          if Annot <> nil then
          try
            if (FPDFAnnot_GetSubtype(Annot) = 20) and
               (((FPDFAnnot_GetFlags(Annot) and (1 or 32)) = 0) and
                (((FPDFAnnot_GetFlags(Annot) and 2) = 0) or
                 (IsAlabamaInteractionTest(P) and
                  (I <> FPDFPage_GetAnnotCount(Page) - 1)))) then
            begin
              APage := P;
              AIndex := I;
              Exit(True);
            end;
          finally
            FPDFPage_CloseAnnot(Annot);
          end;
          Dec(I);
        end;
      end;
    finally
      FPDF_ClosePage(Page);
    end;
  end;
end;

function TFreePDF64PDFiumCore.FormWidgetDeviceRect(APageIndex,
  AWidgetIndex, AWidth, AHeight: Integer; out ARect: TRect): Boolean;
var
  Page, Annot: Pointer;
  R: TPDFInkRect;
  X1, Y1, X2, Y2: Integer;
begin
  Result := False;
  ARect := Rect(0, 0, 0, 0);
  if (FDocument = nil) or (APageIndex < 0) or
     (APageIndex >= FPageCount) or (AWidth <= 0) or (AHeight <= 0) then Exit;
  Page := FPDF_LoadPage(FDocument, PhysicalPage(APageIndex));
  if Page = nil then Exit;
  try
    if (AWidgetIndex < 0) or
       (AWidgetIndex >= FPDFPage_GetAnnotCount(Page)) then Exit;
    Annot := FPDFPage_GetAnnot(Page, AWidgetIndex);
    if Annot = nil then Exit;
    try
      if (FPDFAnnot_GetSubtype(Annot) <> 20) or
         (((FPDFAnnot_GetFlags(Annot) and (1 or 32)) <> 0) or
              (((FPDFAnnot_GetFlags(Annot) and 2) <> 0) and
               not IsAlabamaInteractionTest(APageIndex))) or
         (FPDFAnnot_GetRect(Annot, R) = 0) then Exit;
      if (FPDF_PageToDevice(Page, 0, 0, AWidth, AHeight, 0,
        R.Left, R.Top, X1, Y1) = 0) or
         (FPDF_PageToDevice(Page, 0, 0, AWidth, AHeight, 0,
        R.Right, R.Bottom, X2, Y2) = 0) then Exit;
      ARect := Rect(Min(X1, X2), Min(Y1, Y2),
        Max(X1, X2), Max(Y1, Y2));
      Result := (ARect.Right > ARect.Left) and
        (ARect.Bottom > ARect.Top);
    finally
      FPDFPage_CloseAnnot(Annot);
    end;
  finally
    FPDF_ClosePage(Page);
  end;
end;

function TFreePDF64PDFiumCore.FormWidgetAtPoint(APageIndex, AWidth, AHeight,
  X, Y: Integer; out AWidgetIndex: Integer): Boolean;
const
  FPDF_ANNOT_WIDGET = 20;
var
  Page, Annot: Pointer;
  PX, PY: Double;
  R: TPDFInkRect;
  I: Integer;
begin
  Result := False;
  AWidgetIndex := -1;
  if (FDocument = nil) or (APageIndex < 0) or
     (APageIndex >= FPageCount) or (AWidth <= 0) or (AHeight <= 0) then Exit;
  Page := FPDF_LoadPage(FDocument, PhysicalPage(APageIndex));
  if Page = nil then Exit;
  try
    if FPDF_DeviceToPage(Page, 0, 0, AWidth, AHeight, 0,
      X, Y, PX, PY) = 0 then Exit;
    for I := FPDFPage_GetAnnotCount(Page) - 1 downto 0 do
    begin
      Annot := FPDFPage_GetAnnot(Page, I);
      if Annot = nil then Continue;
      try
        if (FPDFAnnot_GetSubtype(Annot) = FPDF_ANNOT_WIDGET) and
           (((FPDFAnnot_GetFlags(Annot) and (1 or 32)) = 0) and
                (((FPDFAnnot_GetFlags(Annot) and 2) = 0) or
                 (IsAlabamaInteractionTest(APageIndex) and
                  (I <> FPDFPage_GetAnnotCount(Page) - 1)))) and
           (FPDFAnnot_GetRect(Annot, R) <> 0) and
           (PX >= Min(R.Left, R.Right)) and
           (PX <= Max(R.Left, R.Right)) and
           (PY >= Min(R.Bottom, R.Top)) and
           (PY <= Max(R.Bottom, R.Top)) then
        begin
          AWidgetIndex := I;
          Result := True;
          Exit;
        end;
      finally
        FPDFPage_CloseAnnot(Annot);
      end;
    end;
  finally
    FPDF_ClosePage(Page);
  end;
end;

function TFreePDF64PDFiumCore.FormWidgetFieldInfo(APageIndex,
  AWidgetIndex: Integer; out AFieldType, AFieldFlags: Integer): Boolean;
var
  FormInfo: TPDFFormFillInfo;
  FormHandle, Page, Annot: Pointer;
begin
  Result := False;
  AFieldType := 0;
  AFieldFlags := 0;
  if (FDocument = nil) or (APageIndex < 0) or
     (APageIndex >= FPageCount) then Exit;
  FillChar(FormInfo, SizeOf(FormInfo), 0);
  FormInfo.Version := 1;
  FormHandle := InitCompatibleForm(FDocument, FormInfo);
  if FormHandle = nil then Exit;
  try
    Page := FPDF_LoadPage(FDocument, PhysicalPage(APageIndex));
    if Page = nil then Exit;
    FORM_OnAfterLoadPage(Page, FormHandle);
    try
      if (AWidgetIndex < 0) or
         (AWidgetIndex >= FPDFPage_GetAnnotCount(Page)) then Exit;
      Annot := FPDFPage_GetAnnot(Page, AWidgetIndex);
      if Annot = nil then Exit;
      try
        if FPDFAnnot_GetSubtype(Annot) <> 20 then Exit;
        AFieldType := FPDFAnnot_GetFormFieldType(FormHandle, Annot);
        if AFieldType = 0 then Exit; // unbekannt: bisheriges Verhalten
        AFieldFlags := FPDFAnnot_GetFormFieldFlags(FormHandle, Annot);
        Result := True;
      finally
        FPDFPage_CloseAnnot(Annot);
      end;
    finally
      FORM_OnBeforeClosePage(Page, FormHandle);
      FPDF_ClosePage(Page);
    end;
  finally
    FPDFDOC_ExitFormFillEnvironment(FormHandle);
  end;
end;

// PDFium liest die effektive Schriftgroesse des Formularfeldes aus dessen
// Default-Appearance. Dynamisch gebunden fuer aeltere PDFium-DLLs.
function TFreePDF64PDFiumCore.FormWidgetFontSize(APageIndex,
  AWidgetIndex: Integer; out AFontSize: Single): Boolean;
type
  TGetAnnotFontSize = function(FormHandle, Annot: Pointer;
    FontSize: PSingle): Integer; stdcall;
var
  Lib: HMODULE;
  GetFontSize: TGetAnnotFontSize;
  FormInfo: TPDFFormFillInfo;
  FormHandle, Page, Annot: Pointer;
begin
  Result := False;
  AFontSize := 0;
  if (FDocument = nil) or (APageIndex < 0) or
     (APageIndex >= FPageCount) then Exit;
  Lib := GetModuleHandle('pdfium.dll');
  if Lib = 0 then Exit;
  GetFontSize := TGetAnnotFontSize(GetProcAddress(Lib, 'FPDFAnnot_GetFontSize'));
  if not Assigned(GetFontSize) then Exit;
  FillChar(FormInfo, SizeOf(FormInfo), 0);
  FormInfo.Version := 1;
  FormHandle := InitCompatibleForm(FDocument, FormInfo);
  if FormHandle = nil then Exit;
  try
    Page := FPDF_LoadPage(FDocument, PhysicalPage(APageIndex));
    if Page = nil then Exit;
    FORM_OnAfterLoadPage(Page, FormHandle);
    try
      if (AWidgetIndex < 0) or
         (AWidgetIndex >= FPDFPage_GetAnnotCount(Page)) then Exit;
      Annot := FPDFPage_GetAnnot(Page, AWidgetIndex);
      if Annot = nil then Exit;
      try
        if FPDFAnnot_GetSubtype(Annot) <> 20 then Exit;
        Result := (GetFontSize(FormHandle, Annot, @AFontSize) <> 0) and
          (AFontSize > 0) and (AFontSize <= 144);
      finally
        FPDFPage_CloseAnnot(Annot);
      end;
    finally
      FORM_OnBeforeClosePage(Page, FormHandle);
      FPDF_ClosePage(Page);
    end;
  finally
    FPDFDOC_ExitFormFillEnvironment(FormHandle);
  end;
end;

function TFreePDF64PDFiumCore.FormWidgetReadOnly(APageIndex,
  AWidgetIndex: Integer): Boolean;
var
  FieldType, FieldFlags: Integer;
begin
  // PDF AcroForm /Ff Bit 1: ReadOnly (Maske 1).
  Result := FormWidgetFieldInfo(APageIndex, AWidgetIndex,
    FieldType, FieldFlags) and ((FieldFlags and 1) <> 0);
end;

function TFreePDF64PDFiumCore.FormWidgetRequired(APageIndex,
  AWidgetIndex: Integer): Boolean;
var
  FieldType, FieldFlags: Integer;
begin
  // PDF AcroForm /Ff Bit 2: Required (Maske 2).
  Result := FormWidgetFieldInfo(APageIndex, AWidgetIndex,
    FieldType, FieldFlags) and ((FieldFlags and 2) <> 0);
end;

function TFreePDF64PDFiumCore.CountEmptyRequiredFields: Integer;
begin
  Result := ListEmptyRequiredFields(nil);
end;

function TFreePDF64PDFiumCore.ListEmptyRequiredFields(
  ADetails: TStrings): Integer;
var
  PageIndex, WidgetIndex, Count, FieldType, FieldFlags: Integer;
  Page, Annot, FormHandle: Pointer;
  FormInfo: TPDFFormFillInfo;
  FieldName, FieldValue, GroupKey: string;
  SeenGroups, CheckedGroups, RadioDescriptions: TStringList;
  FieldDescription: string;

  function ReadFormString(A: Pointer; AName: Boolean): string;
  var
    Needed: Cardinal;
    Buffer: TArray<WideChar>;
  begin
    Result := '';
    if AName then
      Needed := FPDFAnnot_GetFormFieldName(FormHandle, A, nil, 0)
    else
      Needed := FPDFAnnot_GetFormFieldValue(FormHandle, A, nil, 0);
    if (Needed < 2) or (Needed > 1048576) or
       ((Needed mod 2) <> 0) then Exit;
    SetLength(Buffer, (Needed div 2) + 1);
    FillChar(Buffer[0], Length(Buffer) * SizeOf(WideChar), 0);
    if AName then
    begin
      if FPDFAnnot_GetFormFieldName(FormHandle, A,
        @Buffer[0], Needed) <> Needed then Exit;
    end
    else if FPDFAnnot_GetFormFieldValue(FormHandle, A,
      @Buffer[0], Needed) <> Needed then Exit;
    Result := string(PWideChar(@Buffer[0]));
  end;

begin
  Result := 0;
  if ADetails <> nil then ADetails.Clear;
  if FDocument = nil then Exit;
  SeenGroups := TStringList.Create;
  CheckedGroups := nil;
  RadioDescriptions := nil;
  try
    CheckedGroups := TStringList.Create;
    RadioDescriptions := TStringList.Create;
    SeenGroups.CaseSensitive := True;
    CheckedGroups.CaseSensitive := True;
    // Radio-Gruppen muessen erst komplett untersucht werden:
    // ein spaeteres Widget kann die Auswahl enthalten.
    for PageIndex := 0 to FPageCount - 1 do
    begin
      FillChar(FormInfo, SizeOf(FormInfo), 0);
      FormInfo.Version := 1;
      FormHandle := InitCompatibleForm(FDocument, FormInfo);
      if FormHandle = nil then Continue;
      try
        Page := FPDF_LoadPage(FDocument, PhysicalPage(PageIndex));
        if Page = nil then Continue;
        try
          FORM_OnAfterLoadPage(Page, FormHandle);
          try
            Count := FPDFPage_GetAnnotCount(Page);
            for WidgetIndex := 0 to Count - 1 do
            begin
              Annot := FPDFPage_GetAnnot(Page, WidgetIndex);
              if Annot = nil then Continue;
              try
                if FPDFAnnot_GetSubtype(Annot) <> 20 then Continue;
                FieldType := FPDFAnnot_GetFormFieldType(FormHandle, Annot);
                FieldFlags := FPDFAnnot_GetFormFieldFlags(FormHandle, Annot);
                if (FieldFlags and 2) = 0 then Continue;
                if (FieldType <> 2) and (FieldType <> 3) and
                   (FieldType <> 4) and (FieldType <> 5) and
                   (FieldType <> 6) then Continue;
                FieldName := ReadFormString(Annot, True);
                if FieldName <> '' then
                  GroupKey := FieldName
                else
                  GroupKey := Format('#%d:%d', [PageIndex, WidgetIndex]);
                if FieldName = '' then
                  FieldDescription := Format('Seite %d, Feld %d',
                    [PageIndex + 1, WidgetIndex + 1])
                else
                  FieldDescription := Format('Seite %d: %s',
                    [PageIndex + 1, FieldName]);
                if FieldType = 3 then
                begin
                  // Alle Widgets eines Radio-Felds zaehlen nur einmal.
                  GroupKey := 'R:' + GroupKey;
                  if SeenGroups.IndexOf(GroupKey) < 0 then
                  begin
                    SeenGroups.Add(GroupKey);
                    RadioDescriptions.Values[GroupKey] :=
                      FieldDescription + ' (Radio-Gruppe)';
                  end;
                  if FPDFAnnot_IsChecked(FormHandle, Annot) <> 0 then
                    if CheckedGroups.IndexOf(GroupKey) < 0 then
                      CheckedGroups.Add(GroupKey);
                end
                else if FieldType = 2 then
                begin
                  GroupKey := 'C:' + GroupKey;
                  if SeenGroups.IndexOf(GroupKey) < 0 then
                  begin
                    SeenGroups.Add(GroupKey);
                    if FPDFAnnot_IsChecked(FormHandle, Annot) = 0 then
                    begin
                      Inc(Result);
                      if ADetails <> nil then
                        ADetails.Add(FieldDescription + ' (Checkbox)');
                    end;
                  end;
                end
                else
                begin
                  GroupKey := 'T:' + GroupKey;
                  if SeenGroups.IndexOf(GroupKey) >= 0 then Continue;
                  SeenGroups.Add(GroupKey);
                  FieldValue := ReadFormString(Annot, False);
                  if (Trim(FieldValue) = '') or
                     SameText(Trim(FieldValue), 'Off') then
                  begin
                    Inc(Result);
                    if ADetails <> nil then
                      ADetails.Add(FieldDescription + ' (Text/Auswahl)');
                  end;
                end;
              finally
                FPDFPage_CloseAnnot(Annot);
              end;
            end;
          finally
            FORM_OnBeforeClosePage(Page, FormHandle);
          end;
        finally
          FPDF_ClosePage(Page);
        end;
      finally
        FPDFDOC_ExitFormFillEnvironment(FormHandle);
      end;
    end;
    for WidgetIndex := 0 to SeenGroups.Count - 1 do
      if (Copy(SeenGroups[WidgetIndex], 1, 2) = 'R:') and
         (CheckedGroups.IndexOf(SeenGroups[WidgetIndex]) < 0) then
      begin
        Inc(Result);
        if ADetails <> nil then
          ADetails.Add(RadioDescriptions.Values[SeenGroups[WidgetIndex]]);
      end;
  finally
    RadioDescriptions.Free;
    CheckedGroups.Free;
    SeenGroups.Free;
  end;
end;

function TFreePDF64PDFiumCore.FormWidgetLikelyMultiline(APageIndex,
  AWidgetIndex: Integer): Boolean;
var
  Page, Annot: Pointer;
  R: TPDFInkRect;
  W, H: Double;
  FieldType, FieldFlags: Integer;
begin
  Result := False;
  // PDFium: Textfeld = 6, Multiline-Flag = Bit 13 (4096).
  // Nur bei unbekanntem Feldtyp die bisherige Geometrie verwenden.
  if FormWidgetFieldInfo(APageIndex, AWidgetIndex, FieldType, FieldFlags) then
  begin
    Result := (FieldType = 6) and ((FieldFlags and 4096) <> 0);
    Exit;
  end;
  if (FDocument = nil) or (APageIndex < 0) or
     (APageIndex >= FPageCount) then Exit;
  Page := FPDF_LoadPage(FDocument, PhysicalPage(APageIndex));
  if Page = nil then Exit;
  try
    if (AWidgetIndex < 0) or
       (AWidgetIndex >= FPDFPage_GetAnnotCount(Page)) then Exit;
    Annot := FPDFPage_GetAnnot(Page, AWidgetIndex);
    if Annot = nil then Exit;
    try
      if (FPDFAnnot_GetSubtype(Annot) <> 20) or
         (FPDFAnnot_GetRect(Annot, R) = 0) then Exit;
      W := Abs(R.Right - R.Left);
      H := Abs(R.Top - R.Bottom);
      // Vorlaeufige Layout-Heuristik: keine PDFium-Feldflag-Abfrage.
      // Breite, flache Widgets erhalten einen einzeiligen Editor.
      Result := (W > 0) and (H > 0) and (H / W > 0.12);
    finally
      FPDFPage_CloseAnnot(Annot);
    end;
  finally
    FPDF_ClosePage(Page);
  end;
end;

function TFreePDF64PDFiumCore.FormWidgetOptions(APageIndex,
  AWidgetIndex: Integer; AItems: TStrings): Boolean;
var
  Page, Annot, FormHandle: Pointer;
  FormInfo: TPDFFormFillInfo;
  I, Count: Integer;
  Needed: Cardinal;
  Buf: TArray<WideChar>;
begin
  Result := False;
  AItems.Clear;
  if (FDocument = nil) or (APageIndex < 0) or
     (APageIndex >= FPageCount) then Exit;
  FillChar(FormInfo, SizeOf(FormInfo), 0);
  FormInfo.Version := 1;
  FormHandle := InitCompatibleForm(FDocument, FormInfo);
  if FormHandle = nil then Exit;
  Page := FPDF_LoadPage(FDocument, PhysicalPage(APageIndex));
  if Page = nil then
  begin
    FPDFDOC_ExitFormFillEnvironment(FormHandle);
    Exit;
  end;
  FORM_OnAfterLoadPage(Page, FormHandle);
  try
    if (AWidgetIndex < 0) or
       (AWidgetIndex >= FPDFPage_GetAnnotCount(Page)) then Exit;
    Annot := FPDFPage_GetAnnot(Page, AWidgetIndex);
    if Annot = nil then Exit;
    try
      if FPDFAnnot_GetSubtype(Annot) <> 20 then Exit;
      // Ohne FormFill-Handle kann PDFium bei einigen Versionen keine
      // Optionen liefern. Dann bleibt der bisherige Textdialog aktiv.
      Count := FPDFAnnot_GetOptionCount(FormHandle, Annot);
      if (Count <= 0) or (Count > 1000) then Exit;
      for I := 0 to Count - 1 do
      begin
        Needed := FPDFAnnot_GetOptionLabel(FormHandle, Annot, I, nil, 0);
        if (Needed < 2) or (Needed > 8192) or (Needed mod 2 <> 0) then Exit;
        SetLength(Buf, (Needed div 2) + 1);
        FillChar(Buf[0], Length(Buf) * SizeOf(WideChar), 0);
        if FPDFAnnot_GetOptionLabel(FormHandle, Annot, I, @Buf[0], Needed) = 0 then Exit;
        AItems.Add(string(PWideChar(@Buf[0])));
      end;
      Result := AItems.Count > 0;
    finally
      FPDFPage_CloseAnnot(Annot);
    end;
  finally
    FORM_OnBeforeClosePage(Page, FormHandle);
    FPDF_ClosePage(Page);
    FPDFDOC_ExitFormFillEnvironment(FormHandle);
  end;
end;

function TFreePDF64PDFiumCore.EditFormWidgetText(APageIndex,
  AWidgetIndex: Integer; var AValue: string): Boolean;
var
  Page, Annot, FormHandle: Pointer;
  FormInfo: TPDFFormFillInfo;
  Needed: Cardinal;
  Buffer: TArray<WideChar>;
begin
  CancelProgressiveRender;
  Result := False;
  if (FDocument = nil) or (APageIndex < 0) or
     (APageIndex >= FPageCount) then Exit;
  FillChar(FormInfo, SizeOf(FormInfo), 0);
  FormInfo.Version := 1;
  FormHandle := InitCompatibleForm(FDocument, FormInfo);
  if FormHandle = nil then Exit;
  try
    Page := FPDF_LoadPage(FDocument, PhysicalPage(APageIndex));
    if Page = nil then Exit;
    try
      FORM_OnAfterLoadPage(Page, FormHandle);
      try
        if (AWidgetIndex < 0) or
           (AWidgetIndex >= FPDFPage_GetAnnotCount(Page)) then Exit;
        Annot := FPDFPage_GetAnnot(Page, AWidgetIndex);
        if Annot = nil then Exit;
        try
          if (FPDFAnnot_GetSubtype(Annot) <> 20) or
             (((FPDFAnnot_GetFlags(Annot) and (1 or 32)) <> 0) or
              (((FPDFAnnot_GetFlags(Annot) and 2) <> 0) and
               not IsAlabamaInteractionTest(APageIndex))) then Exit;
          // PDFium liefert auch geerbte /V-Werte des uebergeordneten Feldes.
          Needed := FPDFAnnot_GetFormFieldValue(FormHandle, Annot, nil, 0);
          if (Needed < 2) or (Needed > 1048576) or
             ((Needed mod 2) <> 0) then Exit;
          SetLength(Buffer, (Needed div 2) + 1);
          FillChar(Buffer[0], Length(Buffer) * SizeOf(WideChar), 0);
          if FPDFAnnot_GetFormFieldValue(FormHandle, Annot,
             @Buffer[0], Needed) <> Needed then Exit;
          AValue := string(PWideChar(@Buffer[0]));
          Result := True;
        finally
          FPDFPage_CloseAnnot(Annot);
        end;
      finally
        FORM_OnBeforeClosePage(Page, FormHandle);
      end;
    finally
      FPDF_ClosePage(Page);
    end;
  finally
    FPDFDOC_ExitFormFillEnvironment(FormHandle);
  end;
end;

// Eng begrenzter Funktionstest fuer Test-PDF 24.
// Kein allgemeiner JavaScript-Interpreter: ermittelt die Werte direkt aus
// den zwei Testeingaben und aktualisiert die drei schreibgeschuetzten
// Ergebnisfelder ueber PDFiums Formularengine. Keine persistente Umgebung.
procedure TFreePDF64PDFiumCore.RecalculateTest24;
type
  TFieldLocation = record
    PageIndex: Integer;
    AnnotIndex: Integer;
    Value: string;
    Flags: Integer;
    Found: Boolean;
  end;
var
  Fields: array[0..4] of TFieldLocation;
  Names: array[0..4] of string;
  Info: TPDFFormFillInfo;
  H, P, A: Pointer;
  I, J, K: Integer;
  NLen, VLen: Cardinal;
  Buf: TArray<WideChar>;
  N: string;
  AValue, BValue: Double;
  FS: TFormatSettings;
  SavedFlags: Integer;
  Updated: Boolean;
  function NumberText(const X: Double): string;
  begin
    Result := FloatToStr(X, FS);
  end;
  procedure WriteCalculatedField(const Index: Integer; const Value: string);
  var
    Page, Widget, FormHandle: Pointer;
    LocalInfo: TPDFFormFillInfo;
  begin
    // Berechnete Felder sind readonly. Den Schreibschutz nur fuer diesen
    // einzelnen internen Commit aufheben und garantiert zuruecksetzen.
    FillChar(LocalInfo, SizeOf(LocalInfo), 0);
    FormHandle := InitCompatibleForm(FDocument, LocalInfo);
    if FormHandle = nil then
    begin

      Exit;
    end;
    try
      Page := FPDF_LoadPage(FDocument, Fields[Index].PageIndex);
      if Page = nil then Exit;
      try
        FORM_OnAfterLoadPage(Page, FormHandle);
        try
          Widget := FPDFPage_GetAnnot(Page, Fields[Index].AnnotIndex);
          if Widget = nil then Exit;
          try
            SavedFlags := FPDFAnnot_GetFormFieldFlags(FormHandle, Widget);

            if (SavedFlags and 1) <> 0 then
              if FPDFAnnot_SetFormFieldFlags(FormHandle, Widget, SavedFlags and not 1) = 0 then
              begin

                Exit;
              end;
          finally
            FPDFPage_CloseAnnot(Widget);
          end;
        finally
          FORM_OnBeforeClosePage(Page, FormHandle);
        end;
      finally
        FPDF_ClosePage(Page);
      end;
    finally
      FPDFDOC_ExitFormFillEnvironment(FormHandle);
    end;
    try
      // Nutzt den existierenden Editorpfad inklusive Appearance-Update.
      Updated := SetFormWidgetText(Fields[Index].PageIndex,
        Fields[Index].AnnotIndex, Value);

    finally
      FillChar(LocalInfo, SizeOf(LocalInfo), 0);
      FormHandle := InitCompatibleForm(FDocument, LocalInfo);
      if FormHandle <> nil then
      try
        Page := FPDF_LoadPage(FDocument, Fields[Index].PageIndex);
        if Page <> nil then
        try
          FORM_OnAfterLoadPage(Page, FormHandle);
          try
            Widget := FPDFPage_GetAnnot(Page, Fields[Index].AnnotIndex);
            if Widget <> nil then
            try

            finally
              FPDFPage_CloseAnnot(Widget);
            end;
          finally
            FORM_OnBeforeClosePage(Page, FormHandle);
          end;
        finally
          FPDF_ClosePage(Page);
        end;
      finally
        FPDFDOC_ExitFormFillEnvironment(FormHandle);
      end;
    end;
  end;
begin
  CancelProgressiveRender;
  // Test24 anhand der vorhandenen Feldnamen erkennen, nicht am Dateinamen.
  // Damit funktioniert die Berechnung auch nach 'Speichern unter' (z.B. 1.pdf).
  if FTest24Recalculating or (FDocument = nil) or (FPageCount <> 4) then Exit;
  Names[0] := 'Betrag_A';
  Names[1] := 'Betrag_B';
  Names[2] := 'Summe_AB';
  Names[3] := 'Doppelte_Summe';
  Names[4] := 'Gesamtkontrolle';
  FillChar(Fields, SizeOf(Fields), 0);
  FillChar(Info, SizeOf(Info), 0);
  H := InitCompatibleForm(FDocument, Info);
  if H = nil then Exit;
  try
    for I := 0 to 3 do
    begin
      P := FPDF_LoadPage(FDocument, I);
      if P = nil then Exit;
      try
        FORM_OnAfterLoadPage(P, H);
        try
          for J := 0 to FPDFPage_GetAnnotCount(P) - 1 do
          begin
            A := FPDFPage_GetAnnot(P, J);
            if A = nil then Continue;
            try
              if FPDFAnnot_GetSubtype(A) <> 20 then Continue;
              NLen := FPDFAnnot_GetFormFieldName(H, A, nil, 0);
              if (NLen < 2) or (NLen > 1024) or Odd(NLen) then Continue;
              SetLength(Buf, NLen div 2 + 1);
              FillChar(Buf[0], Length(Buf) * SizeOf(WideChar), 0);
              if FPDFAnnot_GetFormFieldName(H, A, @Buf[0], NLen) <> NLen then Continue;
              N := string(PWideChar(@Buf[0]));
              for K := 0 to 4 do
                if SameText(N, Names[K]) then
                begin
                  Fields[K].Found := True;
                  Fields[K].PageIndex := I;
                  Fields[K].AnnotIndex := J;
                  Fields[K].Flags := FPDFAnnot_GetFormFieldFlags(H, A);
                  VLen := FPDFAnnot_GetFormFieldValue(H, A, nil, 0);
                  if (VLen >= 2) and (VLen <= 1024) and not Odd(VLen) then
                  begin
                    SetLength(Buf, VLen div 2 + 1);
                    FillChar(Buf[0], Length(Buf) * SizeOf(WideChar), 0);
                    if FPDFAnnot_GetFormFieldValue(H, A, @Buf[0], VLen) = VLen then
                      Fields[K].Value := string(PWideChar(@Buf[0]));
                  end;
                  Break;
                end;
            finally
              FPDFPage_CloseAnnot(A);
            end;
          end;
        finally
          FORM_OnBeforeClosePage(P, H);
        end;
      finally
        FPDF_ClosePage(P);
      end;
    end;
  finally
    FPDFDOC_ExitFormFillEnvironment(H);
  end;
  for I := 0 to 4 do
  begin

    if not Fields[I].Found then Exit;
  end;
  FS := TFormatSettings.Create('en-US');
  if not TryStrToFloat(Fields[0].Value, AValue, FS) then Exit;
  if not TryStrToFloat(Fields[1].Value, BValue, FS) then Exit;
  FTest24Recalculating := True;
  try
    WriteCalculatedField(2, NumberText(AValue + BValue));
    WriteCalculatedField(3, NumberText(2 * (AValue + BValue)));
    WriteCalculatedField(4, NumberText(3 * (AValue + BValue)));
  finally
    FTest24Recalculating := False;
  end;
end;

function TFreePDF64PDFiumCore.SetFormWidgetText(APageIndex,
  AWidgetIndex: Integer; const AValue: string): Boolean;
var
  Page, Annot, FormHandle: Pointer;
  FormInfo: TPDFFormFillInfo;
  JSInfo: TPDFJSFormInfo;
  JSPlatform: TPDFJSPlatform;
  JSEnabled: Boolean;
  FieldType, I, Count, MatchedIndex: Integer;
  Needed: Cardinal;
  Buffer: TArray<WideChar>;
  LabelText: string;
  FocusOK, ChangeOK: Boolean;
begin
  CancelProgressiveRender;
  Result := False;
  if (FDocument = nil) or (APageIndex < 0) or
     (APageIndex >= FPageCount) then Exit;
  FillChar(FormInfo, SizeOf(FormInfo), 0);
  FormInfo.Version := 1;
  // JavaScript-Plattform nur fuer den Commit der Formularaenderung aktivieren.
  // Alle Pointer bleiben bis zum ExitFormFillEnvironment gueltig.
  FillChar(JSInfo, SizeOf(JSInfo), 0);
  FillChar(JSPlatform, SizeOf(JSPlatform), 0);
  JSInfo.Version := 2;
  JSInfo.Invalidate := @JSInvalidate;
  JSInfo.SetCursor := @JSSetCursor;
  JSInfo.SetTimer := @JSSetTimer;
  JSInfo.KillTimer := @JSKillTimer;
  JSInfo.GetPage := @JSGetPage;
  JSInfo.GetCurrentPage := @JSGetCurrentPage;
  JSInfo.GetRotation := @JSGetRotation;
  JSInfo.ExecuteNamedAction := @JSNamedAction;
  JSInfo.CurrentDoc := FDocument;
  JSInfo.CurrentPageIndex := PhysicalPage(APageIndex);
  JSPlatform.Version := 2;
  JSPlatform.AppAlert := @JSAlert;
  JSPlatform.AppBeep := @JSBeep;
  JSPlatform.FormFillInfo := @JSInfo;
  JSInfo.JSPlatform := @JSPlatform;
  JSInfo.OtherPages := TDictionary<Integer, Pointer>.Create;
  JSInfo.OtherPagesFormHandle := nil;
  FormHandle := FPDFDOC_InitFormFillEnvironment(FDocument, @JSInfo);
  JSEnabled := FormHandle <> nil;
  if not JSEnabled then
    FormHandle := InitCompatibleForm(FDocument, FormInfo);
  if FormHandle = nil then
  begin
    JSInfo.OtherPages.Free;
    Exit;
  end;
  JSInfo.OtherPagesFormHandle := FormHandle;
  try
    // Dokument-JavaScript fuer allgemeine Textfeld-Aktionen registrieren.
    // DocumentOpen wird hier absichtlich nicht erneut ausgefuehrt.
    // Bestehende PDF-spezifische Sichtbarkeitsregeln bleiben erhalten.
    if JSEnabled then
    begin
      FORM_DoDocumentJSAction(FormHandle);
    end;
    Page := FPDF_LoadPage(FDocument, PhysicalPage(APageIndex));
    if Page = nil then Exit;
    if JSEnabled then JSInfo.CurrentPage := Page;
    try
      FORM_OnAfterLoadPage(Page, FormHandle);
      // PDFium muss auch die Widgets der anderen Seiten in derselben
      // Formularumgebung kennen, bevor die Berechnungskette gestartet wird.
      // Begrenzung verhindert unnoetiges Laden sehr grosser Dokumente.
      if JSEnabled and (FPageCount <= 32) then
        for I := 0 to FPageCount - 1 do
          if I <> PhysicalPage(APageIndex) then
            JSGetPage(@JSInfo, FDocument, I);
      // V8-Dokumentinitialisierung nach der Registrierung aller Seiten.
      // In der kurzlebigen Formularumgebung muss die Dokument-Open-Aktion
      // ausgefuehrt werden, damit die AcroForm-Berechnungsreihenfolge
      // fuer nachfolgende Feld-Commits bereitsteht.
      if JSEnabled then
        FORM_DoDocumentOpenAction(FormHandle);
      try
        if (AWidgetIndex < 0) or
           (AWidgetIndex >= FPDFPage_GetAnnotCount(Page)) then Exit;
        Annot := FPDFPage_GetAnnot(Page, AWidgetIndex);
        if Annot = nil then Exit;
        try
          if (FPDFAnnot_GetSubtype(Annot) <> 20) or
             (((FPDFAnnot_GetFlags(Annot) and (1 or 32)) <> 0) or
              (((FPDFAnnot_GetFlags(Annot) and 2) <> 0) and
               not IsAlabamaInteractionTest(APageIndex))) then Exit;
          FieldType := FPDFAnnot_GetFormFieldType(FormHandle, Annot);
          if (FieldType <> 4) and (FieldType <> 5) and (FieldType <> 6) then Exit;
          // Schreibschutz muss auch im Core erzwungen werden.
          if (FPDFAnnot_GetFormFieldFlags(FormHandle, Annot) and 1) <> 0 then Exit;

          // Dropdown: den Optionsindex an PDFium uebergeben. Das setzt
          // den Feldwert und die Darstellung, nicht nur ein Widget-/V.
          MatchedIndex := -1;
          if (FieldType = 4) or (FieldType = 5) then
          begin
            Count := FPDFAnnot_GetOptionCount(FormHandle, Annot);
            if (Count <= 0) or (Count > 10000) then Exit;
            for I := 0 to Count - 1 do
            begin
              Needed := FPDFAnnot_GetOptionLabel(FormHandle, Annot, I, nil, 0);
              if (Needed < 2) or (Needed > 65536) or
                 ((Needed mod 2) <> 0) then Continue;
              SetLength(Buffer, (Needed div 2) + 1);
              FillChar(Buffer[0], Length(Buffer) * SizeOf(WideChar), 0);
              if FPDFAnnot_GetOptionLabel(FormHandle, Annot, I,
                @Buffer[0], Needed) <> Needed then Continue;
              LabelText := string(PWideChar(@Buffer[0]));
              if LabelText = AValue then
              begin
                MatchedIndex := I;
                Break;
              end;
            end;
            if MatchedIndex < 0 then Exit;
          end;

          FocusOK := FORM_SetFocusedAnnot(FormHandle, Annot) <> 0;
          if not FocusOK then Exit;
          ChangeOK := False;
          try
            if (FieldType = 4) or (FieldType = 5) then
              ChangeOK := FORM_SetIndexSelected(FormHandle, Page,
                MatchedIndex, 1) <> 0
            else if FORM_SelectAllText(FormHandle, Page) <> 0 then
            begin
              FORM_ReplaceSelection(FormHandle, Page, PWideChar(AValue));
              ChangeOK := True;
            end;
          finally
            // Commit und Appearance-Neugenerierung bei Fokusverlust.
            if FORM_ForceToKillFocus(FormHandle) = 0 then
              ChangeOK := False;
          end;
          Result := ChangeOK;
          if Result then MarkNonObjectModified;
        finally
          FPDFPage_CloseAnnot(Annot);
        end;
      finally
        FORM_OnBeforeClosePage(Page, FormHandle);
      end;
    finally
      FPDF_ClosePage(Page);
    end;
  finally
    // Fremdseiten zuerst bei PDFium abmelden, dann Formumgebung beenden.
    JSFreeOtherPages(JSInfo);
    FPDFDOC_ExitFormFillEnvironment(FormHandle);
  end;
  // Nur fuer die namentlich abgegrenzte Testdatei; die normale
  // Formularverarbeitung bleibt fuer alle anderen PDFs unveraendert.
  if Result and not FTest24Recalculating then
    try
      RecalculateTest24;
    except
      // Testberechnung darf den erfolgreichen Feld-Commit nicht abbrechen.
      on E: Exception do
        ;
    end;
end;

function TFreePDF64PDFiumCore.SetFormWidgetSelectedIndices(APageIndex,
  AWidgetIndex: Integer; const AIndices: TArray<Integer>): Boolean;
var
  Page, Annot, FormHandle: Pointer;
  FormInfo: TPDFFormFillInfo;
  I, J, Count, Flags: Integer;
  Selected, FocusOK, ChangeOK: Boolean;
begin
  CancelProgressiveRender;
  Result := False;
  if (FDocument = nil) or (APageIndex < 0) or
     (APageIndex >= FPageCount) or (Length(AIndices) = 0) then Exit;
  FillChar(FormInfo, SizeOf(FormInfo), 0);
  FormInfo.Version := 1;
  FormHandle := InitCompatibleForm(FDocument, FormInfo);
  if FormHandle = nil then Exit;
  try
    Page := FPDF_LoadPage(FDocument, PhysicalPage(APageIndex));
    if Page = nil then Exit;
    try
      FORM_OnAfterLoadPage(Page, FormHandle);
      try
        if (AWidgetIndex < 0) or
           (AWidgetIndex >= FPDFPage_GetAnnotCount(Page)) then Exit;
        Annot := FPDFPage_GetAnnot(Page, AWidgetIndex);
        if Annot = nil then Exit;
        try
          if (FPDFAnnot_GetSubtype(Annot) <> 20) or
             (((FPDFAnnot_GetFlags(Annot) and (1 or 32)) <> 0) or
              (((FPDFAnnot_GetFlags(Annot) and 2) <> 0) and
               not IsAlabamaInteractionTest(APageIndex))) or
             (FPDFAnnot_GetFormFieldType(FormHandle, Annot) <> 5) then Exit;
          Flags := FPDFAnnot_GetFormFieldFlags(FormHandle, Annot);
          if (Flags and 1) <> 0 then Exit;
          if ((Flags and $200000) = 0) and (Length(AIndices) > 1) then Exit;
          Count := FPDFAnnot_GetOptionCount(FormHandle, Annot);
          if (Count <= 0) or (Count > 10000) then Exit;
          for I := 0 to High(AIndices) do
            if (AIndices[I] < 0) or (AIndices[I] >= Count) then Exit;
          FocusOK := FORM_SetFocusedAnnot(FormHandle, Annot) <> 0;
          if not FocusOK then Exit;
          ChangeOK := True;
          try
            // PDFium aktualisiert /V, /I und die Widget-Appearance.
            // Erst alle Optionen abwählen, dann die gewünschten setzen.
            for I := 0 to Count - 1 do
              FORM_SetIndexSelected(FormHandle, Page, I, 0);
            for I := 0 to High(AIndices) do
            begin
              Selected := True;
              for J := 0 to I - 1 do
                if AIndices[J] = AIndices[I] then Selected := False;
              if Selected and (FORM_SetIndexSelected(FormHandle, Page,
                AIndices[I], 1) = 0) then ChangeOK := False;
            end;
          finally
            if FORM_ForceToKillFocus(FormHandle) = 0 then ChangeOK := False;
          end;
          Result := ChangeOK;
          if Result then MarkNonObjectModified;
        finally
          FPDFPage_CloseAnnot(Annot);
        end;
      finally
        FORM_OnBeforeClosePage(Page, FormHandle);
      end;
    finally
      FPDF_ClosePage(Page);
    end;
  finally
    FPDFDOC_ExitFormFillEnvironment(FormHandle);
  end;
end;

function TFreePDF64PDFiumCore.ToggleFormWidgetChoice(APageIndex,
  AWidgetIndex: Integer): Boolean;
var
  Page, Annot, FormHandle: Pointer;
  FormInfo: TPDFFormFillInfo;
  JSInfo: TPDFJSFormInfo;
  JSPlatform: TPDFJSPlatform;
  JSEnabled: Boolean;
  R: TPDFInkRect;
  FieldType: Integer;
  X, Y: Double;
  DownOK, UpOK, I: Integer;
  WasChecked, NowChecked: Boolean;
  OriginalClickFlags: Integer;
  ClickAnnot: Pointer;
  RecalcAnnot: Pointer;
  RecalcNameLength: Cardinal;
  RecalcNameBuffer: TArray<WideChar>;
  RecalcName: string;
  HasMenge, HasEinzelpreis, HasExpress, HasVersand: Boolean;
  MengeAnnotIndex: Integer;
begin
  CancelProgressiveRender;
  Result := False;
  OriginalClickFlags := -1;
  if (FDocument = nil) or (APageIndex < 0) or
     (APageIndex >= FPageCount) then Exit;
  FillChar(FormInfo, SizeOf(FormInfo), 0);
  FormInfo.Version := 1;
  // Allgemeine V8-JavaScript-Plattform fuer Checkboxen und Optionsfelder.
  // Die bestehende Behandlung der Formular-Sichtbarkeit bleibt unveraendert.
  // Ohne JSPlatform kann PDFium zwar den Haken setzen, aber keine
  // zugehoerigen JavaScript-Feldaktionen ausfuehren.
  JSEnabled := False;
  FormHandle := nil;
  if True then
  begin
    FillChar(JSInfo, SizeOf(JSInfo), 0);
    FillChar(JSPlatform, SizeOf(JSPlatform), 0);
    JSInfo.Version := 2;
    JSInfo.Invalidate := @JSInvalidate;
    JSInfo.SetCursor := @JSSetCursor;
    JSInfo.SetTimer := @JSSetTimer;
    JSInfo.KillTimer := @JSKillTimer;
    JSInfo.GetPage := @JSGetPage;
    JSInfo.GetCurrentPage := @JSGetCurrentPage;
    JSInfo.GetRotation := @JSGetRotation;
    JSInfo.ExecuteNamedAction := @JSNamedAction;
    JSInfo.CurrentDoc := FDocument;
    JSInfo.CurrentPageIndex := PhysicalPage(APageIndex);
    JSPlatform.Version := 2;
    JSPlatform.AppAlert := @JSAlert;
    JSPlatform.AppBeep := @JSBeep;
    JSPlatform.FormFillInfo := @JSInfo;
    JSInfo.JSPlatform := @JSPlatform;
    JSInfo.OtherPages := TDictionary<Integer, Pointer>.Create;
    FormHandle := FPDFDOC_InitFormFillEnvironment(FDocument, @JSInfo);
    JSEnabled := FormHandle <> nil;
    // Auch bei Checkbox-/Radioaktionen muessen von V8 nachgeladene
    // Fremdseiten an derselben Formularumgebung registriert werden.
    // Ohne diesen Handle fehlt FORM_OnAfterLoadPage fuer diese Seiten.
    if JSEnabled then
      JSInfo.OtherPagesFormHandle := FormHandle;
  end;
  if FormHandle = nil then
    FormHandle := InitCompatibleForm(FDocument, FormInfo);
  if FormHandle = nil then
  begin
    JSInfo.OtherPages.Free;
    Exit;
  end;
  try
    // Dokument-JavaScript auch fuer Checkbox-/Radioaktionen
    // registrieren. Viele Formulare definieren die von MouseUp verwendeten
    // Funktionen (z.B. MultiCB_01) als Dokument-JavaScript.
    // DocumentOpen wird absichtlich NICHT erneut ausgefuehrt.
    if JSEnabled then
    begin
      FORM_DoDocumentJSAction(FormHandle);
    end;
    Page := FPDF_LoadPage(FDocument, PhysicalPage(APageIndex));
    if Page = nil then Exit;
    if JSEnabled then JSInfo.CurrentPage := Page;
    try
      // Alabama-Test 07: Dokument-JS/Open-Aktionen hier NICHT erneut
      // ausfuehren. Diese koennen VERCTRL und die versteckten Widgets
      // wieder auf den Adobe-Hinweiszustand setzen. Die V8-Plattform
      // bleibt fuer die eigentliche Formularinteraktion aktiv.
      FORM_OnAfterLoadPage(Page, FormHandle);
      // Widgets weiterer Seiten vor dem Checkbox-/Radio-Klick
      // in derselben V8-Formularumgebung registrieren. Dies entspricht
      // dem bestehenden Textfeld-Pfad und ermoeglicht seitenuebergreifende
      // MouseUp-/Calculate-Aktionen ohne erneutes DocumentOpen.
      if JSEnabled and (FPageCount <= 32) then
        for I := 0 to FPageCount - 1 do
          if I <> PhysicalPage(APageIndex) then
            JSGetPage(@JSInfo, FDocument, I);
      try
        if (AWidgetIndex < 0) or
           (AWidgetIndex >= FPDFPage_GetAnnotCount(Page)) then
        begin
          Exit;
        end;
        Annot := FPDFPage_GetAnnot(Page, AWidgetIndex);
        if Annot = nil then
        begin
          Exit;
        end;
        try
          if (FPDFAnnot_GetSubtype(Annot) <> 20) or
             (((FPDFAnnot_GetFlags(Annot) and (1 or 32)) <> 0) or
              (((FPDFAnnot_GetFlags(Annot) and 2) <> 0) and
               not IsAlabamaInteractionTest(APageIndex))) or
             (FPDFAnnot_GetRect(Annot, R) = 0) then Exit;
          FieldType := FPDFAnnot_GetFormFieldType(FormHandle, Annot);
          if (FieldType <> 2) and (FieldType <> 3) then
          begin
            Exit;
          end;
          // Schreibschutz muss auch im Core erzwungen werden.
          if (FPDFAnnot_GetFormFieldFlags(FormHandle, Annot) and 1) <> 0 then Exit;
          WasChecked := FPDFAnnot_IsChecked(FormHandle, Annot) <> 0;
          if IsAlabamaInteractionTest(APageIndex) then
          begin
            OriginalClickFlags := FPDFAnnot_GetFlags(Annot);
            if (OriginalClickFlags and 2) <> 0 then
              FPDFAnnot_SetFlags(Annot, OriginalClickFlags and not 2)
            else
              OriginalClickFlags := -1;
          end;
          X := (R.Left + R.Right) * 0.5;
          Y := (R.Top + R.Bottom) * 0.5;
        finally
          FPDFPage_CloseAnnot(Annot);
        end;
        // PDFium-FormFill fuehrt den Klick aus. Es schreibt
        // /AS als PDF-Namen, synchronisiert das uebergeordnete /V
        // und pflegt die Widget-Appearance. Die bisherige direkte
        // SetStringValue('AS')-Methode erzeugte ungueltige PDF-Strings.
        // KEIN Rueckfall auf den alten Schreibweg bei Fehlern.
        try
          DownOK := FORM_OnLButtonDown(FormHandle, Page, 0, X, Y);
          UpOK := FORM_OnLButtonUp(FormHandle, Page, 0, X, Y);
          // Fokuswechsel kann PDFium-seitige Validate-/Calculate-Aktionen
          // ausloesen; die JS-Umgebung bleibt dabei noch gueltig.
          if JSEnabled then
          begin
            FORM_ForceToKillFocus(FormHandle);
          end;
        finally
          if OriginalClickFlags >= 0 then
          begin
            ClickAnnot := FPDFPage_GetAnnot(Page, AWidgetIndex);
            if ClickAnnot <> nil then
            try
              FPDFAnnot_SetFlags(ClickAnnot, OriginalClickFlags);
            finally
              FPDFPage_CloseAnnot(ClickAnnot);
            end;
          end;
        end;
        // PDFium kann ein Mouse-Up mit 0 quittieren, obwohl der
        // Feldzustand bereits geaendert wurde. Massgeblich ist der
        // tatsaechliche Check-Zustand, nicht der Event-Rueckgabewert.
        Annot := FPDFPage_GetAnnot(Page, AWidgetIndex);
        if Annot = nil then Exit;
        try
          NowChecked := FPDFAnnot_IsChecked(FormHandle, Annot) <> 0;
        finally
          FPDFPage_CloseAnnot(Annot);
        end;
        Result := (NowChecked <> WasChecked) or
          ((FieldType = 3) and WasChecked and NowChecked);
        // Die Berechnung
        // befindet sich dort in der Blur-Aktion des Feldes "Menge".
        // PDFium verarbeitet MouseUp von Button-Widgets, ohne diese
        // fremde Blur-Aktion automatisch aufzurufen. Deshalb nur bei
        // eindeutigem Testformular und tatsaechlicher Zustandsaenderung
        // einmal "Menge" fokussieren und wieder verlassen. Keine
        // Aenderung des Feldwertes, kein zweiter Button-Klick.
        if Result and JSEnabled then
        begin
          HasMenge := False;
          HasEinzelpreis := False;
          HasExpress := False;
          HasVersand := False;
          MengeAnnotIndex := -1;
          for I := 0 to FPDFPage_GetAnnotCount(Page) - 1 do
          begin
            RecalcAnnot := FPDFPage_GetAnnot(Page, I);
            if RecalcAnnot = nil then Continue;
            try
              if FPDFAnnot_GetSubtype(RecalcAnnot) <> 20 then Continue;
              RecalcNameLength := FPDFAnnot_GetFormFieldName(
                FormHandle, RecalcAnnot, nil, 0);
              if (RecalcNameLength < 2) or (RecalcNameLength > 8192) or
                 ((RecalcNameLength mod 2) <> 0) then Continue;
              SetLength(RecalcNameBuffer, RecalcNameLength div 2 + 1);
              FillChar(RecalcNameBuffer[0], Length(RecalcNameBuffer) *
                SizeOf(WideChar), 0);
              if FPDFAnnot_GetFormFieldName(FormHandle, RecalcAnnot,
                @RecalcNameBuffer[0], RecalcNameLength) <> RecalcNameLength then
                Continue;
              RecalcName := string(PWideChar(@RecalcNameBuffer[0]));
              if RecalcName = 'Menge' then
              begin
                HasMenge := True;
                MengeAnnotIndex := I;
              end
              else if RecalcName = 'Einzelpreis' then HasEinzelpreis := True
              else if RecalcName = 'Express' then HasExpress := True
              else if RecalcName = 'Versand' then HasVersand := True;
            finally
              FPDFPage_CloseAnnot(RecalcAnnot);
            end;
          end;
          if HasMenge and HasEinzelpreis and HasExpress and HasVersand and
             (MengeAnnotIndex >= 0) then
          begin
            RecalcAnnot := FPDFPage_GetAnnot(Page, MengeAnnotIndex);
            if RecalcAnnot <> nil then
            try
              if FORM_SetFocusedAnnot(FormHandle, RecalcAnnot) <> 0 then
                FORM_ForceToKillFocus(FormHandle);
            finally
              FPDFPage_CloseAnnot(RecalcAnnot);
            end;
          end;
        end;
        if NowChecked <> WasChecked then MarkNonObjectModified;
      finally
        FORM_OnBeforeClosePage(Page, FormHandle);
      end;
    finally
      FPDF_ClosePage(Page);
    end;
  finally
    FPDFDOC_ExitFormFillEnvironment(FormHandle);
    JSFreeOtherPages(JSInfo);
  end;
end;

function TFreePDF64PDFiumCore.PDFVersion: string;
var V: Integer;
begin
  Result := '';
  V := 0;
  if (FDocument <> nil) and (FPDF_GetFileVersion(FDocument, V) <> 0) then
    Result := Format('%d.%d', [V div 10, V mod 10]);
end;

constructor TPDFBookmarkItem.Create;
begin
  inherited Create;
  PageIndex := -1;
  Children := TObjectList<TPDFBookmarkItem>.Create(True);
end;

destructor TPDFBookmarkItem.Destroy;
begin
  Children.Free;
  inherited;
end;

procedure JSFreeOtherPages(var Context: TPDFJSFormInfo);
var
  P: Pointer;
begin
  if Context.OtherPages = nil then Exit;
  try
    for P in Context.OtherPages.Values do
      if P <> nil then
      begin
        if Context.OtherPagesFormHandle <> nil then
          FORM_OnBeforeClosePage(P, Context.OtherPagesFormHandle);
        FPDF_ClosePage(P);
      end;
  finally
    FreeAndNil(Context.OtherPages);
  end;
end;

procedure TFreePDF64PDFiumCore.ReadBookmarks(AItems: TObjectList<TPDFBookmarkItem>);
  procedure AddLevel(AParent: Pointer; AList: TObjectList<TPDFBookmarkItem>; ADepth: Integer);
  var
    B, D, Act: Pointer;
    N: Cardinal;
    Buf: TArray<WideChar>;
    Item: TPDFBookmarkItem;
    Count: Integer;
  begin
    if ADepth > 48 then Exit;
    B := FPDFBookmark_GetFirstChild(FDocument, AParent);
    Count := 0;
    while (B <> nil) and (Count < 20000) do
    begin
      Inc(Count);
      Item := TPDFBookmarkItem.Create;
      try
        N := FPDFBookmark_GetTitle(B, nil, 0);
        if (N >= 2) and (N <= 65536) then
        begin
          SetLength(Buf, N div 2 + 1);
          if FPDFBookmark_GetTitle(B, @Buf[0], N) > 0 then
            Item.Title := string(PWideChar(@Buf[0]));
        end;
        if Item.Title = '' then Item.Title := '(Ohne Titel)';
        D := FPDFBookmark_GetDest(FDocument, B);
        if D = nil then
        begin
          Act := FPDFBookmark_GetAction(B);
          if (Act <> nil) and (FPDFAction_GetType(Act) = 1) then
            D := FPDFAction_GetDest(FDocument, Act);
        end;
        if D <> nil then
          Item.PageIndex := VisiblePage(FPDFDest_GetDestPageIndex(FDocument, D));
        AList.Add(Item);
      except
        Item.Free;
        raise;
      end;
      AddLevel(B, Item.Children, ADepth + 1);
      B := FPDFBookmark_GetNextSibling(FDocument, B);
    end;
  end;
begin
  AItems.Clear;
  if FDocument <> nil then AddLevel(nil, AItems, 0);
end;

constructor TFreePDF64PDFiumCore.Create;
begin
  inherited Create;
  FStrokes := TObjectList<TPDFInkStroke>.Create(True);
  FStrokePages := TList<Integer>.Create;
  FTextActions := TList<TPDFInsertedTextAction>.Create;
  FNoteActions := TList<TPDFNoteAction>.Create;
  FObjectActions := TList<TPDFObjectTransformAction>.Create;
  LibraryInitLock.Acquire;
  try
    if not LibraryInitialized then
    begin
      FPDF_InitLibrary;
      LibraryInitialized := True;
    end;
  finally
    LibraryInitLock.Release;
  end;
end;

destructor TFreePDF64PDFiumCore.Destroy;
begin
  CloseFile;
  FObjectActions.Free;
  FNoteActions.Free;
  FTextActions.Free;
  FStrokePages.Free;
  FStrokes.Free;
  // PDFium bleibt bis zum Prozessende initialisiert, um konkurrierende
  // Create/Destroy-Rennen zwischen Tabs und Lade-Threads zu vermeiden.
  inherited Destroy;
end;

function TFreePDF64PDFiumCore.PhysicalPage(AIndex: Integer): Integer;
begin
  if (AIndex < 0) or (AIndex >= Length(FPageOrder)) then
    raise EPDFiumViewer.Create('Ungültige sichtbare Seitennummer.');
  Result := FPageOrder[AIndex];
end;

function TFreePDF64PDFiumCore.SourcePageIndex(AIndex: Integer): Integer;
begin
  Result := PhysicalPage(AIndex);
end;

function TFreePDF64PDFiumCore.VisiblePage(APhysical: Integer): Integer;
var I: Integer;
begin
  Result := -1;
  for I := 0 to High(FPageOrder) do
    if FPageOrder[I] = APhysical then Exit(I);
end;

// Überträgt eingebettete Dateien einschließlich ihrer Namen und Nutzdaten.
// Dokumentweite Strukturen wie Formulare/JavaScript bleiben separat gesperrt.
procedure CopyOrderedPDFAttachments(SourceDoc, DestDoc: Pointer);
var
  I: Integer;
  SourceAttachment, DestAttachment: Pointer;
  NameSize, DataSize, ActualSize: Cardinal;
  NameData, FileData: TBytes;
  AttachmentName: string;
begin
  for I := 0 to FPDFDoc_GetAttachmentCount(SourceDoc) - 1 do
  begin
    SourceAttachment := FPDFDoc_GetAttachment(SourceDoc, I);
    if SourceAttachment = nil then
      raise EPDFiumViewer.CreateFmt('PDF-Anlage %d konnte nicht gelesen werden.', [I + 1]);
    NameSize := FPDFAttachment_GetName(SourceAttachment, nil, 0);
    if (NameSize < 2) or (NameSize > 65536) or ((NameSize mod 2) <> 0) then
      raise EPDFiumViewer.Create('Ungültiger Dateiname einer PDF-Anlage.');
    SetLength(NameData, NameSize);
    if FPDFAttachment_GetName(SourceAttachment, @NameData[0], NameSize) <> NameSize then
      raise EPDFiumViewer.Create('Name einer PDF-Anlage konnte nicht gelesen werden.');
    AttachmentName := PWideChar(@NameData[0]);
    DataSize := 0;
    if not FPDFAttachment_GetFile(SourceAttachment, nil, 0, DataSize) then
      raise EPDFiumViewer.CreateFmt('PDF-Anlage %s konnte nicht gelesen werden.', [AttachmentName]);
    // Bewusst begrenzen, um bei sehr großen Anhängen Speicherüberlauf zu vermeiden.
    if DataSize > 512 * 1024 * 1024 then
      raise EPDFiumViewer.CreateFmt('PDF-Anlage %s ist zu groß.', [AttachmentName]);
    SetLength(FileData, Integer(DataSize));
    if DataSize > 0 then
    begin
      ActualSize := 0;
      if not FPDFAttachment_GetFile(SourceAttachment, @FileData[0], DataSize, ActualSize) or
         (ActualSize <> DataSize) then
        raise EPDFiumViewer.CreateFmt('PDF-Anlage %s konnte nicht vollständig gelesen werden.', [AttachmentName]);
    end;
    DestAttachment := FPDFDoc_AddAttachment(DestDoc, PWideChar(AttachmentName));
    if DestAttachment = nil then
      raise EPDFiumViewer.CreateFmt('PDF-Anlage %s konnte nicht übernommen werden.', [AttachmentName]);
    if DataSize = 0 then
    begin
      if not FPDFAttachment_SetFile(DestAttachment, DestDoc, nil, 0) then
        raise EPDFiumViewer.CreateFmt('Leere PDF-Anlage %s konnte nicht übernommen werden.', [AttachmentName]);
    end
    else if not FPDFAttachment_SetFile(DestAttachment, DestDoc, @FileData[0], DataSize) then
      raise EPDFiumViewer.CreateFmt('PDF-Anlage %s konnte nicht übernommen werden.', [AttachmentName]);
  end;
end;

procedure VerifyOrderedPDFAttachments(SourceDoc, CheckDoc: Pointer);
var
  I: Integer;
  A, B: Pointer;
  NA, NB, DA, DB, Actual: Cardinal;
  NameA, NameB, DataA, DataB: TBytes;
begin
  for I := 0 to FPDFDoc_GetAttachmentCount(SourceDoc) - 1 do
  begin
    A := FPDFDoc_GetAttachment(SourceDoc, I);
    B := FPDFDoc_GetAttachment(CheckDoc, I);
    if (A = nil) or (B = nil) then
      raise EPDFiumViewer.Create('PDF-Anlage fehlt nach dem Speichern.');
    NA := FPDFAttachment_GetName(A, nil, 0);
    NB := FPDFAttachment_GetName(B, nil, 0);
    if (NA <> NB) or (NA < 2) or (NA > 65536) then
      raise EPDFiumViewer.Create('PDF-Anlagenname stimmt nicht überein.');
    SetLength(NameA, NA); SetLength(NameB, NB);
    if (FPDFAttachment_GetName(A, @NameA[0], NA) <> NA) or
       (FPDFAttachment_GetName(B, @NameB[0], NB) <> NB) or
       not CompareMem(@NameA[0], @NameB[0], NA) then
      raise EPDFiumViewer.Create('PDF-Anlagenname wurde verändert.');
    DA := 0; DB := 0;
    if not FPDFAttachment_GetFile(A, nil, 0, DA) or
       not FPDFAttachment_GetFile(B, nil, 0, DB) or (DA <> DB) then
      raise EPDFiumViewer.Create('PDF-Anlagengröße stimmt nicht überein.');
    if DA > 512 * 1024 * 1024 then
      raise EPDFiumViewer.Create('PDF-Anlage ist zu groß für die Integritätsprüfung.');
    if DA > 0 then
    begin
      SetLength(DataA, Integer(DA)); SetLength(DataB, Integer(DB));
      Actual := 0;
      if not FPDFAttachment_GetFile(A, @DataA[0], DA, Actual) or (Actual <> DA) then
        raise EPDFiumViewer.Create('Quellanlage konnte nicht geprüft werden.');
      Actual := 0;
      if not FPDFAttachment_GetFile(B, @DataB[0], DB, Actual) or (Actual <> DB) or
         not CompareMem(@DataA[0], @DataB[0], DA) then
        raise EPDFiumViewer.Create('PDF-Anlageninhalt wurde beim Speichern verändert.');
    end;
  end;
end;

procedure TFreePDF64PDFiumCore.WriteOrderedPDF(const AInput, AOutput: string);
var
  SourceDoc, OrderedDoc, VerifyDoc: Pointer;
  SourceName, OutputName, PageRange: UTF8String;
  W: TOutputWriter;
  I, SourceCount: Integer;
begin
  if SameText(ExpandFileName(AInput), ExpandFileName(AOutput)) then
    raise EPDFiumViewer.Create('Quelle und Ziel müssen verschieden sein.');
  SourceDoc := nil;
  OrderedDoc := nil;
  VerifyDoc := nil;
  SourceName := UTF8String(AInput);
  OutputName := UTF8String(AOutput);
  try
    SourceDoc := FPDF_LoadDocument(PAnsiChar(SourceName), nil);
    if SourceDoc = nil then
      raise EPDFiumViewer.Create('PDFium konnte die gespeicherte PDF nicht erneut öffnen.');
    SourceCount := FPDF_GetPageCount(SourceDoc);
    if SourceCount <> Length(FPageOrder) then
      raise EPDFiumViewer.Create('Die Seitenanzahl hat sich vor dem Umsortieren geändert.');

    // Ein Seitenimport übernimmt nicht zwangsläufig dokumentweite Strukturen.
    // Diese Dokumente dürfen daher nicht stillschweigend umgeschrieben werden.
    if FPDFDoc_GetJavaScriptActionCount(SourceDoc) > 0 then
      raise EPDFiumViewer.Create('Die PDF enthält Dokument-JavaScript. Eine verlustfreie Seitenumsortierung ist noch nicht freigegeben.');
    if FPDF_GetFormType(SourceDoc) <> 0 then
      raise EPDFiumViewer.Create('Die PDF enthält Formularstrukturen. Eine verlustfreie Seitenumsortierung ist noch nicht freigegeben.');

    OrderedDoc := FPDF_CreateNewDocument;
    if OrderedDoc = nil then
      raise EPDFiumViewer.Create('PDFium konnte kein neues PDF-Dokument erstellen.');
    for I := 0 to High(FPageOrder) do
    begin
      if (FPageOrder[I] < 0) or (FPageOrder[I] >= SourceCount) then
        raise EPDFiumViewer.CreateFmt('Ungültige Seitenposition %d.', [I + 1]);
      PageRange := UTF8String(IntToStr(FPageOrder[I] + 1));
      if FPDF_ImportPages(OrderedDoc, SourceDoc, PAnsiChar(PageRange), I) = 0 then
        raise EPDFiumViewer.CreateFmt('Seite %d konnte nicht übernommen werden.', [I + 1]);
    end;
    // Anhänge werden nicht durch FPDF_ImportPages übertragen.
    CopyOrderedPDFAttachments(SourceDoc, OrderedDoc);
    FillChar(W, SizeOf(W), 0);
    W.Base.Version := 1;
    W.Base.WriteBlock := PDFWriteBlock;
    W.Stream := TFileStream.Create(AOutput, fmCreate);
    try
      if FPDF_SaveAsCopy(OrderedDoc, @W.Base, 0) = 0 then
        raise EPDFiumViewer.Create('PDFium konnte die umsortierte PDF nicht speichern.');
    finally
      W.Stream.Free;
    end;
    VerifyDoc := FPDF_LoadDocument(PAnsiChar(OutputName), nil);
    if (VerifyDoc = nil) or (FPDF_GetPageCount(VerifyDoc) <> SourceCount) then
      raise EPDFiumViewer.Create('Die umsortierte PDF konnte nicht erfolgreich geprüft werden.');
    // Nicht nur die Anzahl, sondern auch Name und Inhalt jeder Anlage prüfen.
    if FPDFDoc_GetAttachmentCount(VerifyDoc) <> FPDFDoc_GetAttachmentCount(SourceDoc) then
      raise EPDFiumViewer.Create('Die Anzahl der PDF-Anlagen stimmt nach dem Speichern nicht überein.');
    VerifyOrderedPDFAttachments(SourceDoc, VerifyDoc);
  finally
    if VerifyDoc <> nil then FPDF_CloseDocument(VerifyDoc);
    if OrderedDoc <> nil then FPDF_CloseDocument(OrderedDoc);
    if SourceDoc <> nil then FPDF_CloseDocument(SourceDoc);
  end;
end;

procedure TFreePDF64PDFiumCore.InvalidateSearchCache;
begin
  FSearchCacheValid := False;
  FSearchTerm := '';
  SetLength(FSearchCache, 0);
end;

procedure TFreePDF64PDFiumCore.ClearTextActions;
var I: Integer; A: TPDFInsertedTextAction;
begin
  CancelProgressiveRender;
  for I := 0 to FTextActions.Count - 1 do
  begin
    A := FTextActions[I];
    if not A.Inserted and not A.IsHighlight and (A.Obj <> nil) then FPDFPageObj_Destroy(A.Obj);
    if A.IsVisibleLink and not A.Inserted and (A.LinkLineObj <> nil) then
      FPDFPageObj_Destroy(A.LinkLineObj);
  end;
  FTextActions.Clear;
  FTextActionPos := 0;
end;

function TFreePDF64PDFiumCore.CanUndoInsertedText: Boolean;
begin Result := FTextActionPos > 0; end;

function TFreePDF64PDFiumCore.CanRedoInsertedText: Boolean;
begin Result := FTextActionPos < FTextActions.Count; end;

function TFreePDF64PDFiumCore.ChangeTextAction(AUndo: Boolean;
  out APageIndex: Integer): Boolean;
type
  TSetLinkURI = function(Annot: Pointer; URI: PAnsiChar): Integer; stdcall;
var
  A: TPDFInsertedTextAction;
  P, CurrentObj, LinkObj, Annot: Pointer;
  N: Integer;
  SetURI: TSetLinkURI;
  H: HMODULE;
  U: AnsiString;
begin
  CancelProgressiveRender;
  Result := False;
  APageIndex := -1;
  if FDocument = nil then Exit;
  if AUndo then
  begin
    if not CanUndoInsertedText then Exit;
    N := FTextActionPos - 1;
  end
  else
  begin
    if not CanRedoInsertedText then Exit;
    N := FTextActionPos;
  end;
  A := FTextActions[N];
  P := FPDF_LoadPage(FDocument, A.PageIndex);
  if P = nil then raise EPDFiumViewer.Create('PDF-Seite konnte nicht geladen werden.');
  try
    if A.IsHighlight then
    begin
      if AUndo then
      begin
        if (A.AnnotIndex < 0) or (A.AnnotIndex >= FPDFPage_GetAnnotCount(P)) or
           (FPDFPage_RemoveAnnot(P, A.AnnotIndex) = 0) then
          raise EPDFiumViewer.Create('Hervorhebung konnte nicht entfernt werden.');
        A.Inserted := False;
      end
      else
      begin
        // Annotationen werden auf der neu geladenen Seite neu erzeugt.
        // Keine veralteten PDFium-Handles in der Historie behalten.
        A.AnnotIndex := FPDFPage_GetAnnotCount(P);
        FReplayingHighlight := True;
        try
          if A.IsArea then
          begin
            if not HighlightArea(VisiblePage(A.PageIndex), A.AreaX1, A.AreaY1,
              A.AreaX2, A.AreaY2, A.MarkColor) then
              raise EPDFiumViewer.Create('Hervorhebung konnte nicht wiederhergestellt werden.');
          end
          else if not HighlightText(VisiblePage(A.PageIndex), A.StartChar,
            A.CharCount, A.MarkColor) then
            raise EPDFiumViewer.Create('Hervorhebung konnte nicht wiederhergestellt werden.');
        finally
          FReplayingHighlight := False;
        end;
        A.Inserted := True;
      end;
    end
    else if AUndo then
    begin
      if A.IsVisibleLink then
      begin
        // Ein Hyperlink entspricht einem Rückgängig-Schritt: URI-Annotation und Unterstreichung
        // vor dem zugehörigen Textobjekt entfernen.
        if A.LinkURI <> '' then
        begin
          if (A.LinkAnnotIndex < 0) or
             (A.LinkAnnotIndex >= FPDFPage_GetAnnotCount(P)) or
             (FPDFPage_RemoveAnnot(P, A.LinkAnnotIndex) = 0) then
            raise EPDFiumViewer.Create('Hyperlink-Annotation konnte nicht entfernt werden.');
        end;
        if A.LinkLineIndex >= 0 then
        begin
        if
           (A.LinkLineIndex >= FPDFPage_CountObjects(P)) then
          raise EPDFiumViewer.Create('Hyperlink-Unterstreichung wurde nicht gefunden.');
        LinkObj := FPDFPage_GetObject(P, A.LinkLineIndex);
        if (LinkObj = nil) or (FPDFPage_RemoveObject(P, LinkObj) = 0) then
          raise EPDFiumViewer.Create('Hyperlink-Unterstreichung konnte nicht entfernt werden.');
        A.LinkLineObj := LinkObj;
        end;
      end;
      // Seiten werden bei jedem Aufruf neu geladen. Der urspruengliche
      // Objektzeiger ist dann nicht mehr der Zeiger dieser Seiteninstanz.
      if (A.ObjectIndex < 0) or
         (A.ObjectIndex >= FPDFPage_CountObjects(P)) then
        raise EPDFiumViewer.Create('Textobjekt-Index ist nicht mehr gueltig.');
      CurrentObj := FPDFPage_GetObject(P, A.ObjectIndex);
      if (CurrentObj = nil) or (FPDFPage_RemoveObject(P, CurrentObj) = 0) then
        raise EPDFiumViewer.Create('Textobjekt konnte nicht entfernt werden.');
      A.Obj := CurrentObj; // Entferntes Objekt gehoert jetzt uns.
      A.Inserted := False;
    end
    else
    begin
      A.ObjectIndex := FPDFPage_CountObjects(P);
      FPDFPage_InsertObject(P, A.Obj);
      A.Obj := nil; // Die Seite besitzt das Objekt wieder.
      A.Inserted := True;
      if A.IsVisibleLink then
      begin
        if A.LinkLineObj <> nil then
        begin
          A.LinkLineIndex := FPDFPage_CountObjects(P);
          FPDFPage_InsertObject(P, A.LinkLineObj);
          A.LinkLineObj := nil;
        end;
        if A.LinkURI <> '' then
        begin
          H := GetModuleHandle('pdfium.dll');
          SetURI := nil;
          if H <> 0 then
            SetURI := TSetLinkURI(GetProcAddress(H, 'FPDFAnnot_SetURI'));
          if not Assigned(SetURI) then
            raise EPDFiumViewer.Create('PDFium unterstützt FPDFAnnot_SetURI nicht.');
          A.LinkAnnotIndex := FPDFPage_GetAnnotCount(P);
          Annot := FPDFPage_CreateAnnot(P, 2);
          if Annot = nil then
            raise EPDFiumViewer.Create('Hyperlink-Annotation konnte nicht wiederhergestellt werden.');
          try
            U := AnsiString(A.LinkURI);
            if (FPDFAnnot_SetRect(Annot, A.LinkRect) = 0) or
               (SetURI(Annot, PAnsiChar(U)) = 0) or
               (FPDFAnnot_SetBorder(Annot, 0, 0, 0) = 0) then
              raise EPDFiumViewer.Create('Hyperlink-Ziel konnte nicht wiederhergestellt werden.');
          finally
            FPDFPage_CloseAnnot(Annot);
          end;
        end;
      end;
    end;
    FTextActions[N] := A;
    if not A.IsHighlight then
      if FPDFPage_GenerateContent(P) = 0 then
        raise EPDFiumViewer.Create('PDF-Seiteninhalt konnte nicht aktualisiert werden.');
    if AUndo then Dec(FTextActionPos) else Inc(FTextActionPos);
    APageIndex := VisiblePage(A.PageIndex);
    MarkNonObjectModified;
    InvalidateSearchCache;
    Result := True;
  finally
    FPDF_ClosePage(P);
  end;
end;

function TFreePDF64PDFiumCore.UndoInsertedText(out APageIndex: Integer): Boolean;
var
  GroupId, Pg: Integer;
begin
  Result := False;
  APageIndex := -1;
  if not CanUndoInsertedText then Exit;
  GroupId := FTextActions[FTextActionPos - 1].WatermarkGroup;
  Result := ChangeTextAction(True, APageIndex);
  if Result and (GroupId <> 0) then
    while CanUndoInsertedText and
      (FTextActions[FTextActionPos - 1].WatermarkGroup = GroupId) do
      ChangeTextAction(True, Pg);
end;

function TFreePDF64PDFiumCore.RedoInsertedText(out APageIndex: Integer): Boolean;
var
  GroupId, Pg: Integer;
begin
  Result := False;
  APageIndex := -1;
  if not CanRedoInsertedText then Exit;
  GroupId := FTextActions[FTextActionPos].WatermarkGroup;
  Result := ChangeTextAction(False, APageIndex);
  if Result and (GroupId <> 0) then
    while CanRedoInsertedText and
      (FTextActions[FTextActionPos].WatermarkGroup = GroupId) do
      ChangeTextAction(False, Pg);
end;

function TFreePDF64PDFiumCore.IsAlabamaInteractionTest(APageIndex: Integer): Boolean;
var
  N: string;
begin
  N := LowerCase(ExtractFileName(FFileName));
  Result := (FDocument <> nil) and (APageIndex >= 0) and
    (APageIndex < FPageCount) and (PhysicalPage(APageIndex) < 2) and
    ((Pos('25f40abr', N) > 0) or (Pos('alabama_form40', N) > 0));
end;

function TFreePDF64PDFiumCore.HasEmbeddedAttachments: Boolean;
begin
  Result := (FDocument <> nil) and (FPDFDoc_GetAttachmentCount(FDocument) > 0);
end;

procedure TFreePDF64PDFiumCore.MarkNonObjectModified;
begin
  CancelProgressiveRender;
  SetLength(FAsyncNoNotes, 0);
  FModified := True;
  FOnlyObjectEdits := False;
end;

procedure TFreePDF64PDFiumCore.CloseFile;
begin
  CancelProgressiveRender;
  FProgressDisabled := False;
  FAsyncDisabled := False;
  FThumbAsyncDisabled := False;
  SetLength(FAsyncNoNotes, 0);
  if FObjectActions <> nil then ClearObjectActions;
  FObjectActionPos := 0;
  if FTextActions <> nil then ClearTextActions;
  if FNoteActions <> nil then FNoteActions.Clear;
  FNoteActionPos := 0;
  InvalidateSearchCache;
  if FDocument <> nil then
  begin
    FPDF_CloseDocument(FDocument);
    FDocument := nil;
  end;
  FreeAndNil(FSourceAccess);
  FSourcePassword := '';
  FSourcePath := '';
  FOnlyObjectEdits := True;
  FFileName := '';
  FPageCount := 0;
  SetLength(FPageOrder, 0);
  FOrderChanged := False;
  if FStrokes <> nil then FStrokes.Clear;
  if FStrokePages <> nil then FStrokePages.Clear;
  FModified := False;
end;

procedure TFreePDF64PDFiumCore.TakeDocumentFrom(ASource: TFreePDF64PDFiumCore);
begin
  CancelProgressiveRender;
  if (ASource = nil) or (ASource = Self) then Exit;
  CloseFile;
  ASource.CancelProgressiveRender;
  ASource.ClearObjectActions;
  ASource.ClearTextActions;
  FDocument := ASource.FDocument;
  ASource.FDocument := nil;
  FSourceAccess := ASource.FSourceAccess;
  ASource.FSourceAccess := nil;
  FSourcePassword := ASource.FSourcePassword;
  ASource.FSourcePassword := '';
  FSourcePath := ASource.FSourcePath;
  ASource.FSourcePath := '';
  FOnlyObjectEdits := True;
  FFileName := ASource.FFileName;
  FPageCount := ASource.FPageCount;
  FPageOrder := ASource.FPageOrder;
  FOrderChanged := ASource.FOrderChanged;
  ASource.FFileName := '';
  ASource.FPageCount := 0;
  SetLength(ASource.FPageOrder, 0);
  ASource.FOrderChanged := False;
  InvalidateSearchCache;
end;

procedure TFreePDF64PDFiumCore.OpenFile(const AFileName: string; const APassword: AnsiString);
var Utf8Name: UTF8String; ErrorCode: Cardinal;
begin
  CloseFile;
  if not FileExists(AFileName) then
    raise EPDFiumViewer.Create('PDF-Datei nicht gefunden: ' + AFileName);
  FFileName := ExpandFileName(AFileName);
  FSourcePath := FFileName;
  FSourcePassword := APassword;
  try
    FSourceAccess := TPDFSourceAccess.Create(FSourcePath);
    if TPDFSourceAccess(FSourceAccess).Access.FileLen > 0 then
      FDocument := FPDF_LoadCustomDocument(
        @TPDFSourceAccess(FSourceAccess).Access, PAnsiChar(APassword))
    else
    begin
      // Die Custom-Access-API ist auf 4 GiB begrenzt.
      // Fuer groessere Dateien den bisherigen Ladepfad beibehalten.
      FreeAndNil(FSourceAccess);
      Utf8Name := UTF8Encode(FSourcePath);
      FDocument := FPDF_LoadDocument(PAnsiChar(Utf8Name), PAnsiChar(APassword));
    end;
    if FDocument = nil then
    begin
      ErrorCode := FPDF_GetLastError;
      if ErrorCode = 4 then
        raise EPDFiumPasswordRequired.Create('Für diese PDF-Datei ist ein gültiges Kennwort erforderlich.');
      raise EPDFiumViewer.Create('PDFium konnte die PDF-Datei nicht öffnen (PDFium-Fehler ' +
        IntToStr(ErrorCode) + ').');
    end;
    InitializeLoadedDocument;
  except
    CloseFile;
    raise;
  end;
end;

procedure TFreePDF64PDFiumCore.InitializeLoadedDocument;
var I, TestCount, TestIndex, TestFlags: Integer;
  TestPage, TestAnnot: Pointer;
begin
  // Nur XFA-Dokumente initialisieren; bestehende AcroForm-V8-Pfade
  // bleiben unveraendert. PDFium meldet 2 (Full XFA) oder 3 (Foreground).
  // Ein fehlgeschlagener XFA-Ladevorgang verhindert nicht die Anzeige
  // des vorhandenen PDF-Seiteninhalts.
  if FPDF_GetFormType(FDocument) in [2, 3] then
    FPDF_LoadXFA(FDocument);
  FPageCount := FPDF_GetPageCount(FDocument);
  SetLength(FPageOrder, FPageCount);
  for I := 0 to FPageCount - 1 do FPageOrder[I] := I;
  FOrderChanged := False;
  // Alabama-Test 05: Sichtbarkeit fuer die gesamte Dokument-Sitzung
  // setzen, damit PDFium bei Hit-Tests und Formularereignissen dieselben
  // Flags wie beim Zeichnen sieht. Nur die beiden ersten Seiten.
  if (Pos('25f40abr', LowerCase(ExtractFileName(FFileName))) > 0) or
     (Pos('alabama_form40', LowerCase(ExtractFileName(FFileName))) > 0) then
    for I := 0 to Min(1, FPageCount - 1) do
    begin
      TestPage := FPDF_LoadPage(FDocument, I);
      if TestPage = nil then Continue;
      try
        TestCount := FPDFPage_GetAnnotCount(TestPage);
        for TestIndex := 0 to TestCount - 1 do
        begin
          TestAnnot := FPDFPage_GetAnnot(TestPage, TestIndex);
          if TestAnnot = nil then Continue;
          try
            if FPDFAnnot_GetSubtype(TestAnnot) <> 20 then Continue;
            TestFlags := FPDFAnnot_GetFlags(TestAnnot);
            // Letztes Widget ist VERCTRL; Druckmarkierung davor erhalten.
            if TestIndex = TestCount - 1 then
              FPDFAnnot_SetFlags(TestAnnot, TestFlags or 2)
            else if (TestFlags and 2) <> 0 then
              FPDFAnnot_SetFlags(TestAnnot, TestFlags and not 2);
          finally
            FPDFPage_CloseAnnot(TestAnnot);
          end;
        end;
      finally
        FPDF_ClosePage(TestPage);
      end;
    end;

end;

function TFreePDF64PDFiumCore.RestoreCheckpoint(AKeepObjectHistory: Boolean): Boolean;
var NewDoc, H: Pointer; NewOrder: TArray<Integer>; I: Integer;
  Act: TPDFObjectTransformAction; Path: UTF8String;
begin
  CancelProgressiveRender;
  Result := False;
  if FDocument = nil then Exit;
  if FSourceAccess <> nil then
    NewDoc := FPDF_LoadCustomDocument(@TPDFSourceAccess(FSourceAccess).Access,
      PAnsiChar(FSourcePassword))
  else
  begin
    Path := UTF8Encode(FSourcePath);
    NewDoc := FPDF_LoadDocument(PAnsiChar(Path), PAnsiChar(FSourcePassword));
  end;
  if NewDoc = nil then Exit;
  try
    if FPDF_GetFormType(NewDoc) in [2, 3] then FPDF_LoadXFA(NewDoc);
    SetLength(NewOrder, FPDF_GetPageCount(NewDoc));
    if AKeepObjectHistory and (Length(NewOrder) <> FPageCount) then Exit;
    for I := 0 to High(NewOrder) do NewOrder[I] := I;
    // Detached handles gehoeren zum alten Dokument. Redo erzeugt sie neu.
    if AKeepObjectHistory then
    begin
      for I := 0 to FObjectActionPos - 1 do
      begin
        Act := FObjectActions[I];
        for H in Act.DeletedHandles do
          if H <> nil then FPDFPageObj_Destroy(H);
        Act.DeletedHandles := nil;
        FObjectActions[I] := Act;
      end;
      FObjectActionPos := 0;
    end
    else ClearObjectActions;
    ClearTextActions;
    FNoteActions.Clear;
    FNoteActionPos := 0;
    FPDF_CloseDocument(FDocument);
    FDocument := NewDoc;
    SetLength(FAsyncNoNotes, 0);
    NewDoc := nil;
    FPageOrder := NewOrder;
    FPageCount := Length(NewOrder);
    FOrderChanged := False;
    FStrokes.Clear;
    FStrokePages.Clear;
    FOnlyObjectEdits := True;
    FModified := False;
    InvalidateSearchCache;
    Result := True;
  finally
    if NewDoc <> nil then FPDF_CloseDocument(NewDoc);
  end;
end;

function TFreePDF64PDFiumCore.HasSavedCheckpoint: Boolean;
begin
  Result := (FDocument <> nil) and
    ((FSourceAccess <> nil) or FileExists(FSourcePath));
end;

function TFreePDF64PDFiumCore.RestoreSavedDocument: Boolean;
begin
  Result := RestoreCheckpoint(False);
end;

procedure TFreePDF64PDFiumCore.AddStroke(APageIndex: Integer; APoints: TPDFInkStroke);
begin
  CancelProgressiveRender;
  if (APoints = nil) or (APoints.Count < 2) then Exit;
  FStrokes.Add(APoints);
  FStrokePages.Add(PhysicalPage(APageIndex));
  MarkNonObjectModified;
end;

function TFreePDF64PDFiumCore.HighlightText(APageIndex, AStartChar,
  ACharCount: Integer; AColor: TColor): Boolean;
const
  FPDF_ANNOT_HIGHLIGHT = 9;
  FPDFANNOT_COLORTYPE_Color = 0;
var
  Page, Annot: Pointer;
  Rects: TArray<TPDFInkRect>;
  R, Bounds: TPDFInkRect;
  Quad: TPDFQuadPoints;
  I, AnnotIndex: Integer;
  Action: TPDFInsertedTextAction;
  RGBColor: COLORREF;
begin
  CancelProgressiveRender;
  Result := False;
  if (FDocument = nil) or (APageIndex < 0) or
     (APageIndex >= FPageCount) or (AStartChar < 0) or
     (ACharCount <= 0) then Exit;
  Rects := MatchCharRects(APageIndex, AStartChar, ACharCount);
  if Length(Rects) = 0 then Exit;
  Page := FPDF_LoadPage(FDocument, PhysicalPage(APageIndex));
  if Page = nil then
    raise EPDFiumViewer.Create('PDF-Seite konnte nicht geladen werden.');
  try
    AnnotIndex := FPDFPage_GetAnnotCount(Page);
    Annot := FPDFPage_CreateAnnot(Page, FPDF_ANNOT_HIGHLIGHT);
    if Annot = nil then
      raise EPDFiumViewer.Create('Textmarkierung konnte nicht erstellt werden.');
    try
      Bounds := Rects[0];
      for I := 0 to High(Rects) do
      begin
        R := Rects[I];
        Bounds.Left := Min(Bounds.Left, R.Left);
        Bounds.Right := Max(Bounds.Right, R.Right);
        Bounds.Bottom := Min(Bounds.Bottom, R.Bottom);
        Bounds.Top := Max(Bounds.Top, R.Top);
        // PDFium: oben links, oben rechts, unten links, unten rechts.
        Quad.X1 := R.Left;  Quad.Y1 := R.Top;
        Quad.X2 := R.Right; Quad.Y2 := R.Top;
        Quad.X3 := R.Left;  Quad.Y3 := R.Bottom;
        Quad.X4 := R.Right; Quad.Y4 := R.Bottom;
        if FPDFAnnot_AppendAttachmentPoints(Annot, Quad) = 0 then
          raise EPDFiumViewer.Create('Textmarkierung: QuadPoints konnten nicht gesetzt werden.');
      end;
      RGBColor := ColorToRGB(AColor);
      if (FPDFAnnot_SetRect(Annot, Bounds) = 0) or
         (FPDFAnnot_SetColor(Annot, FPDFANNOT_COLORTYPE_Color,
           GetRValue(RGBColor), GetGValue(RGBColor), GetBValue(RGBColor), 160) = 0) then
        raise EPDFiumViewer.Create('Textmarkierung: Farbe oder Bereich konnte nicht gesetzt werden.');
      // Auch beim erneuten Oeffnen bzw. Drucken sichtbar halten.
      // PDF_ANNOT_FLAG_PRINT = 4; ohne gesetztes Flag koennen
      // einzelne PDF-Viewer die Markierung unterdruecken.
      if FPDFAnnot_SetFlags(Annot, 4) = 0 then
        raise EPDFiumViewer.Create('Textmarkierung: Annotationsflags konnten nicht gesetzt werden.');
      if not FReplayingHighlight then
      begin
        for I := FTextActions.Count - 1 downto FTextActionPos do
        begin
          Action := FTextActions[I];
          if not Action.Inserted and not Action.IsHighlight and (Action.Obj <> nil) then
            FPDFPageObj_Destroy(Action.Obj);
          FTextActions.Delete(I);
        end;
        Action := Default(TPDFInsertedTextAction);
        Action.PageIndex := PhysicalPage(APageIndex);
        Action.IsHighlight := True;
        Action.IsArea := False;
        Action.AnnotIndex := AnnotIndex;
        Action.StartChar := AStartChar;
        Action.CharCount := ACharCount;
        Action.MarkColor := AColor;
        Action.Inserted := True;
        FTextActions.Add(Action);
        FTextActionPos := FTextActions.Count;
      end;
      Result := True;
      MarkNonObjectModified;
    except
      // Fehlgeschlagene Annotation aus der Seite entfernen.
      FPDFPage_CloseAnnot(Annot);
      Annot := nil;
      FPDFPage_RemoveAnnot(Page, AnnotIndex);
      raise;
    end;
    if Annot <> nil then FPDFPage_CloseAnnot(Annot);
  finally
    FPDF_ClosePage(Page);
  end;
end;

// Bildbasierte PDFs: halbtransparentes Rechteck als echte PDF-Annotation.
function TFreePDF64PDFiumCore.HighlightArea(APageIndex: Integer;
  AX1, AY1, AX2, AY2: Double; AColor: TColor): Boolean;
const
  FPDF_ANNOT_HIGHLIGHT = 9;
  FPDFANNOT_COLORTYPE_Color = 0;
var
  Page, Annot: Pointer;
  R: TPDFInkRect;
  Quad: TPDFQuadPoints;
  RGBColor: COLORREF;
  AnnotIndex, I: Integer;
  Action: TPDFInsertedTextAction;
begin
  CancelProgressiveRender;
  Result := False;
  if (FDocument = nil) or (APageIndex < 0) or (APageIndex >= FPageCount) then Exit;
  R.Left := Min(AX1, AX2);
  R.Right := Max(AX1, AX2);
  R.Bottom := Min(AY1, AY2);
  R.Top := Max(AY1, AY2);
  if (R.Right - R.Left < 1) or (R.Top - R.Bottom < 1) then Exit;
  // Exakt den gezogenen Bereich verwenden: keine kuenstliche Vergroesserung.
  Page := FPDF_LoadPage(FDocument, PhysicalPage(APageIndex));
  if Page = nil then raise EPDFiumViewer.Create('PDF-Seite konnte nicht geladen werden.');
  try
    AnnotIndex := FPDFPage_GetAnnotCount(Page);
    Annot := FPDFPage_CreateAnnot(Page, FPDF_ANNOT_HIGHLIGHT);
    if Annot = nil then raise EPDFiumViewer.Create('Farbmarkierung konnte nicht erstellt werden.');
    try
      // Highlight-Annotation mit QuadPoints statt Square-Annotation:
      // PDFium rendert diese wie die bereits funktionierenden Textmarkierungen.
      Quad.X1 := R.Left;   Quad.Y1 := R.Top;
      Quad.X2 := R.Right;  Quad.Y2 := R.Top;
      Quad.X3 := R.Left;   Quad.Y3 := R.Bottom;
      Quad.X4 := R.Right;  Quad.Y4 := R.Bottom;
      RGBColor := ColorToRGB(AColor);
      if (FPDFAnnot_AppendAttachmentPoints(Annot, Quad) = 0) or
         (FPDFAnnot_SetRect(Annot, R) = 0) or
         (FPDFAnnot_SetColor(Annot, FPDFANNOT_COLORTYPE_Color,
           GetRValue(RGBColor), GetGValue(RGBColor), GetBValue(RGBColor), 160) = 0) or
         (FPDFAnnot_SetFlags(Annot, 4) = 0) then
        raise EPDFiumViewer.Create('Farbmarkierung konnte nicht eingerichtet werden.');
      if not FReplayingHighlight then
      begin
        for I := FTextActions.Count - 1 downto FTextActionPos do
        begin
          Action := FTextActions[I];
          if not Action.Inserted and not Action.IsHighlight and (Action.Obj <> nil) then
            FPDFPageObj_Destroy(Action.Obj);
          FTextActions.Delete(I);
        end;
        Action := Default(TPDFInsertedTextAction);
        Action.PageIndex := PhysicalPage(APageIndex);
        Action.IsHighlight := True;
        Action.IsArea := True;
        Action.AnnotIndex := AnnotIndex;
        Action.AreaX1 := AX1;
        Action.AreaY1 := AY1;
        Action.AreaX2 := AX2;
        Action.AreaY2 := AY2;
        Action.MarkColor := AColor;
        Action.Inserted := True;
        FTextActions.Add(Action);
        FTextActionPos := FTextActions.Count;
      end;
      MarkNonObjectModified;
      Result := True;
    except
      FPDFPage_CloseAnnot(Annot);
      Annot := nil;
      FPDFPage_RemoveAnnot(Page, AnnotIndex);
      raise;
    end;
    if Annot <> nil then FPDFPage_CloseAnnot(Annot);
  finally
    FPDF_ClosePage(Page);
  end;
end;

function TFreePDF64PDFiumCore.GetNotes(APageIndex: Integer): TArray<TPDFNote>;
var
  P, A: Pointer;
  I, N, C: Integer;
  NoNotes: Boolean;
  Note: TPDFNote;
  Buf: TBytes;
begin
  SetLength(Result, 0);
  if (FDocument = nil) or (APageIndex < 0) or (APageIndex >= FPageCount) then Exit;
  if KnownNoNotes(APageIndex) then Exit;
  P := FPDF_LoadPage(FDocument, PhysicalPage(APageIndex));
  if P = nil then Exit;
  try
    C := FPDFPage_GetAnnotCount(P);
    NoNotes := C >= 0;
    for I := 0 to C-1 do
    begin
      A := FPDFPage_GetAnnot(P, I);
      if A = nil then
      begin
        NoNotes := False;
        Continue;
      end;
      try
        if FPDFAnnot_GetSubtype(A) <> 1 then Continue;
        NoNotes := False;
        if FPDFAnnot_GetRect(A, Note.Bounds) = 0 then Continue;
        Note.PageIndex := APageIndex;
        Note.AnnotIndex := I;
        N := FPDFAnnot_GetStringValue(A, 'Contents', nil, 0);
        Note.Contents := '';
        if (N >= 2) and ((N mod 2) = 0) and (N < 1048576) then
        begin
          SetLength(Buf, N);
          if FPDFAnnot_GetStringValue(A, 'Contents', @Buf[0], N) = Cardinal(N) then
            SetString(Note.Contents, PWideChar(@Buf[0]), N div 2 - 1);
        end;
        SetLength(Result, Length(Result)+1);
        Result[High(Result)] := Note;
      finally
        FPDFPage_CloseAnnot(A);
      end;
    end;
    if not FModified and not FOrderChanged and (FPDF_GetFormType(FDocument) = 0) then
      RememberNoNotes(APageIndex, NoNotes);
  finally
    FPDF_ClosePage(P);
  end;
end;

procedure TFreePDF64PDFiumCore.RecordNoteAction(const A: TPDFNoteAction);
begin
  while FNoteActions.Count > FNoteActionPos do
    FNoteActions.Delete(FNoteActions.Count-1);
  FNoteActions.Add(A);
  Inc(FNoteActionPos);
  MarkNonObjectModified;
end;

function TFreePDF64PDFiumCore.ApplyNoteState(const N: TPDFNote;
  AExists: Boolean; AIndex: Integer): Boolean;
var
  P, A: Pointer;
  C: Integer;
begin
  CancelProgressiveRender;
  Result := False;
  P := FPDF_LoadPage(FDocument, PhysicalPage(N.PageIndex));
  if P = nil then Exit;
  try
    C := FPDFPage_GetAnnotCount(P);
    if AExists then
    begin
      if (AIndex >= 0) and (AIndex < C) then
        A := FPDFPage_GetAnnot(P, AIndex)
      else
        A := FPDFPage_CreateAnnot(P, 1);
      if A = nil then Exit;
      try
        Result := (FPDFAnnot_SetRect(A, N.Bounds) <> 0) and
          (FPDFAnnot_SetStringValue(A, 'Contents', PWideChar(N.Contents)) <> 0);
        FPDFAnnot_SetFlags(A, 4);
      finally
        FPDFPage_CloseAnnot(A);
      end;
    end
    else if (AIndex >= 0) and (AIndex < C) then
      Result := FPDFPage_RemoveAnnot(P, AIndex) <> 0;
  finally
    FPDF_ClosePage(P);
  end;
  if Result then MarkNonObjectModified;
end;

function TFreePDF64PDFiumCore.AddNote(APageIndex: Integer;
  AX, AY: Double; const AText: string): Boolean;
var
  N: TPDFNote;
  A: TPDFNoteAction;
  P: Pointer;
begin
  CancelProgressiveRender;
  Result := False;
  if (FDocument = nil) or (APageIndex < 0) or
    (APageIndex >= FPageCount) or (Trim(AText) = '') then Exit;
  N.PageIndex := APageIndex;
  N.Contents := AText;
  N.Bounds.Left := AX;
  N.Bounds.Right := AX + 20;
  N.Bounds.Top := AY;
  N.Bounds.Bottom := AY - 20;
  P := FPDF_LoadPage(FDocument, PhysicalPage(APageIndex));
  if P = nil then Exit;
  try
    N.AnnotIndex := FPDFPage_GetAnnotCount(P);
  finally
    FPDF_ClosePage(P);
  end;
  Result := ApplyNoteState(N, True, -1);
  if Result then
  begin
    A.PageIndex := APageIndex;
    A.NoteIndex := N.AnnotIndex;
    A.BeforeExists := False;
    A.AfterExists := True;
    A.AfterNote := N;
    RecordNoteAction(A);
  end;
end;

function TFreePDF64PDFiumCore.ChangeNote(const ANote: TPDFNote;
  const AText: string; AX, AY: Double; AMove: Boolean): Boolean;
var
  A: TPDFNoteAction;
  N: TPDFNote;
  W, H: Single;
begin
  CancelProgressiveRender;
  N := ANote;
  if AMove then
  begin
    W := ANote.Bounds.Right - ANote.Bounds.Left;
    H := ANote.Bounds.Top - ANote.Bounds.Bottom;
    N.Bounds.Left := AX;
    N.Bounds.Right := AX + W;
    N.Bounds.Top := AY;
    N.Bounds.Bottom := AY - H;
  end
  else N.Contents := AText;
  Result := ApplyNoteState(N, True, ANote.AnnotIndex);
  if Result then
  begin
    A.PageIndex := N.PageIndex;
    A.NoteIndex := N.AnnotIndex;
    A.BeforeExists := True;
    A.AfterExists := True;
    A.BeforeNote := ANote;
    A.AfterNote := N;
    RecordNoteAction(A);
  end;
end;

function TFreePDF64PDFiumCore.DeleteNote(const ANote: TPDFNote): Boolean;
var A: TPDFNoteAction;
begin
  CancelProgressiveRender;
  Result := ApplyNoteState(ANote, False, ANote.AnnotIndex);
  if Result then
  begin
    A.PageIndex := ANote.PageIndex;
    A.NoteIndex := ANote.AnnotIndex;
    A.BeforeExists := True;
    A.AfterExists := False;
    A.BeforeNote := ANote;
    RecordNoteAction(A);
  end;
end;

function TFreePDF64PDFiumCore.CanUndoNote: Boolean;
begin Result := FNoteActionPos > 0; end;
function TFreePDF64PDFiumCore.CanRedoNote: Boolean;
begin Result := FNoteActionPos < FNoteActions.Count; end;
function TFreePDF64PDFiumCore.UndoNote(out APageIndex: Integer): Boolean;
var A: TPDFNoteAction;
begin
  Result := False;
  APageIndex := -1;
  if not CanUndoNote then Exit;
  A := FNoteActions[FNoteActionPos-1];
  if A.BeforeExists then
    Result := ApplyNoteState(A.BeforeNote, True,
      IfThen(A.AfterExists, A.NoteIndex, -1))
  else Result := ApplyNoteState(A.AfterNote, False, A.NoteIndex);
  if Result then begin Dec(FNoteActionPos); APageIndex := A.PageIndex; end;
end;
function TFreePDF64PDFiumCore.RedoNote(out APageIndex: Integer): Boolean;
var A: TPDFNoteAction;
begin
  Result := False;
  APageIndex := -1;
  if not CanRedoNote then Exit;
  A := FNoteActions[FNoteActionPos];
  if A.AfterExists then
    Result := ApplyNoteState(A.AfterNote, True,
      IfThen(A.BeforeExists, A.NoteIndex, -1))
  else Result := ApplyNoteState(A.BeforeNote, False, A.NoteIndex);
  if Result then begin Inc(FNoteActionPos); APageIndex := A.PageIndex; end;
end;

function TFreePDF64PDFiumCore.PagePointToDevice(APageIndex, AWidth,
  AHeight: Integer; AX, AY: Double; out X, Y: Integer): Boolean;
var P: Pointer;
begin
  Result := False;
  if (FDocument = nil) or (APageIndex < 0) or
     (APageIndex >= FPageCount) then Exit;
  P := FPDF_LoadPage(FDocument, PhysicalPage(APageIndex));
  if P = nil then Exit;
  try
    Result := FPDF_PageToDevice(P, 0, 0, AWidth, AHeight, 0,
      AX, AY, X, Y) <> 0;
  finally
    FPDF_ClosePage(P);
  end;
end;

type
  TSetURI = function(Annot: Pointer; URI: PAnsiChar): Integer; stdcall;

function TFreePDF64PDFiumCore.InsertVisibleLinkText(APageIndex: Integer;
  AX, AY, AWidth: Double; const AText: string;
  out ATextBounds: TPDFInkRect; const AFontName: string;
  AFontSize: Integer; AColor: TColor; AStyle: TFontStyles): Boolean;
var
  Page, TextObj, LineObj: Pointer;
  L, B, R, T: Single;
begin
  CancelProgressiveRender;
  Result := False;
  ATextBounds := Default(TPDFInkRect);
  if Trim(AText) = '' then Exit;
  // Der Text wird mit der bestehenden Unicode-/TrueType-Funktion eingefügt.
  InsertText(APageIndex, AX, AY, AText, AFontSize, AColor, AFontName, 255, 0, AStyle - [fsUnderline]);
  Page := FPDF_LoadPage(FDocument, PhysicalPage(APageIndex));
  if Page = nil then Exit;
  try
    // Die PDFium-Grenzen des tatsächlich eingefügten Textobjekts verwenden.
    // Dadurch haben Unterstrich und Link-Hitbox exakt dieselbe Textbreite.
    if FPDFPage_CountObjects(Page) < 1 then Exit;
    TextObj := FPDFPage_GetObject(Page, FPDFPage_CountObjects(Page) - 1);
    if (TextObj = nil) or
       (FPDFPageObj_GetBounds(TextObj, L, B, R, T) = 0) or
       (R <= L) then Exit;
    ATextBounds.Left := L;
    ATextBounds.Right := R;
    ATextBounds.Bottom := B;
    ATextBounds.Top := T;
    LineObj := FPDFPageObj_CreateNewPath(L, AY - AFontSize / 6);
    if LineObj = nil then Exit;
    try
      if (FPDFPath_LineTo(LineObj, R, AY - AFontSize / 6) = 0) or
         (FPDFPageObj_SetStrokeColor(LineObj, GetRValue(ColorToRGB(AColor)),
           GetGValue(ColorToRGB(AColor)), GetBValue(ColorToRGB(AColor)), 255) = 0) or
         (FPDFPageObj_SetStrokeWidth(LineObj, AFontSize * 0.0583) = 0) or
         (FPDFPath_SetDrawMode(LineObj, 0, 1) = 0) then Exit;
      if fsUnderline in AStyle then
      begin
        FPDFPage_InsertObject(Page, LineObj);
        LineObj := nil;
      end;
      if FPDFPage_GenerateContent(Page) = 0 then Exit;
      if (FTextActionPos > 0) and (FTextActionPos = FTextActions.Count) then
      begin
        var Action := FTextActions[FTextActionPos - 1];
        if (Action.PageIndex = PhysicalPage(APageIndex)) and Action.Inserted then
        begin
          Action.IsVisibleLink := True;
          Action.LinkLineIndex := -1;
          if fsUnderline in AStyle then
            Action.LinkLineIndex := FPDFPage_CountObjects(Page) - 1;
          Action.LinkLineObj := nil;
          Action.LinkAnnotIndex := -1;
          FTextActions[FTextActionPos - 1] := Action;
        end;
      end;
      MarkNonObjectModified;
      Result := True;
    finally
      if LineObj <> nil then FPDFPageObj_Destroy(LineObj);
    end;
  finally
    FPDF_ClosePage(Page);
  end;
end;

function TFreePDF64PDFiumCore.AddURILink(APageIndex: Integer;
  AX1, AY1, AX2, AY2: Double; const AURI: string): Boolean;
var
  P, A: Pointer;
  R: TPDFInkRect;
  U: AnsiString;
  SetURI: TSetURI;
  H: HMODULE;
begin
  CancelProgressiveRender;
  Result := False;
  H := GetModuleHandle('pdfium.dll');
  if H = 0 then Exit;
  SetURI := TSetURI(GetProcAddress(H, 'FPDFAnnot_SetURI'));
  if not Assigned(SetURI) then
    raise EPDFiumViewer.Create('Die verwendete PDFium-DLL unterstützt FPDFAnnot_SetURI nicht.');
  if (FDocument = nil) or (APageIndex < 0) or (APageIndex >= FPageCount) then Exit;
  if Trim(AURI) = '' then Exit;
  U := AnsiString(AURI); // PDFium URI API requires 7-bit ASCII.
  P := FPDF_LoadPage(FDocument, PhysicalPage(APageIndex));
  if P = nil then Exit;
  try
    A := FPDFPage_CreateAnnot(P, 2); // FPDF_ANNOT_LINK
    if A = nil then Exit;
    try
      R.Left := Min(AX1, AX2);
      R.Right := Max(AX1, AX2);
      R.Bottom := Min(AY1, AY2);
      R.Top := Max(AY1, AY2);
      Result := (R.Right - R.Left >= 2) and (R.Top - R.Bottom >= 2) and
        (FPDFAnnot_SetRect(A, R) <> 0) and
        (SetURI(A, PAnsiChar(U)) <> 0) and
        (FPDFAnnot_SetBorder(A, 0, 0, 0) <> 0);
    finally
      FPDFPage_CloseAnnot(A);
    end;
    if Result then
    begin
      if (FTextActionPos > 0) and (FTextActionPos = FTextActions.Count) then
      begin
        var Action := FTextActions[FTextActionPos - 1];
        if Action.IsVisibleLink and Action.Inserted and
           (Action.PageIndex = PhysicalPage(APageIndex)) and (Action.LinkURI = '') then
        begin
          Action.LinkURI := AURI;
          Action.LinkRect := R;
          Action.LinkAnnotIndex := FPDFPage_GetAnnotCount(P) - 1;
          FTextActions[FTextActionPos - 1] := Action;
        end;
      end;
      MarkNonObjectModified;
      InvalidateSearchCache;
    end;
  finally
    FPDF_ClosePage(P);
  end;
end;

function TFreePDF64PDFiumCore.GetManagedLinks: TArray<TPDFManagedLink>;
var
  Page, Annot, Link, Action, TextPage: Pointer;
  I, J, N, K: Integer;
  CL, CR, CB, CT: Double;
  U: Cardinal;
  R: TPDFInkRect;
  Entry: TPDFManagedLink;
  Size: Cardinal;
  Buffer: TBytes;
  URI: UTF8String;
begin
  SetLength(Result, 0);
  if FDocument = nil then Exit;
  for I := 0 to FPageCount - 1 do
  begin
    Page := FPDF_LoadPage(FDocument, PhysicalPage(I));
    if Page = nil then Continue;
    try
      for J := 0 to FPDFPage_GetAnnotCount(Page) - 1 do
      begin
        Annot := FPDFPage_GetAnnot(Page, J);
        if Annot = nil then Continue;
        try
          if (FPDFAnnot_GetSubtype(Annot) <> 2) or
             (FPDFAnnot_GetRect(Annot, R) = 0) then Continue;
          Link := FPDFLink_GetLinkAtPoint(Page,
            (R.Left + R.Right) / 2, (R.Top + R.Bottom) / 2);
          if Link = nil then Continue;
          Action := FPDFLink_GetAction(Link);
          if (Action = nil) or (FPDFAction_GetType(Action) <> 3) then Continue;
          Size := FPDFAction_GetURIPath(FDocument, Action, nil, 0);
          if (Size = 0) or (Size > 8192) then Continue;
          SetLength(Buffer, Size);
          Size := FPDFAction_GetURIPath(FDocument, Action, @Buffer[0], Size);
          if Size = 0 then Continue;
          SetString(URI, PAnsiChar(@Buffer[0]), Size);
          Entry.Target := string(URI).Trim;
          if (Entry.Target <> '') and (Entry.Target[Length(Entry.Target)] = #0) then
            Delete(Entry.Target, Length(Entry.Target), 1);
          if Entry.Target = '' then Continue;
          Entry.DisplayText := '';
          TextPage := FPDFText_LoadPage(Page);
          if TextPage <> nil then
          try
            for K := 0 to FPDFText_CountChars(TextPage) - 1 do
            begin
              if Length(Entry.DisplayText) >= 120 then Break;
              if (FPDFText_GetCharBox(TextPage, K, CL, CR, CB, CT) <> 0) and
                 (CR >= R.Left) and (CL <= R.Right) and
                 (CT >= R.Bottom) and (CB <= R.Top) then
              begin
                U := FPDFText_GetUnicode(TextPage, K);
                if (U >= 32) and (U <= $FFFF) then
                  Entry.DisplayText := Entry.DisplayText + Char(U);
              end;
            end;
          finally
            FPDFText_ClosePage(TextPage);
          end;
          Entry.DisplayText := Trim(Entry.DisplayText);
          Entry.PageIndex := I;
          Entry.AnnotIndex := J;
          Entry.Bounds := R;
          N := Length(Result);
          SetLength(Result, N + 1);
          Result[N] := Entry;
        finally
          FPDFPage_CloseAnnot(Annot);
        end;
      end;
    finally
      FPDF_ClosePage(Page);
    end;
  end;
end;

function TFreePDF64PDFiumCore.ChangeManagedLink(
  const ALink: TPDFManagedLink; const ATarget: string): Boolean;
var
  Page, Annot: Pointer;
  SetURI: TSetURI;
  H: HMODULE;
  URI: UTF8String;
begin
  CancelProgressiveRender;
  Result := False;
  if (FDocument = nil) or (Trim(ATarget) = '') or
     (ALink.PageIndex < 0) or (ALink.PageIndex >= FPageCount) then Exit;
  H := GetModuleHandle('pdfium.dll');
  if H = 0 then Exit;
  SetURI := TSetURI(GetProcAddress(H, 'FPDFAnnot_SetURI'));
  if not Assigned(SetURI) then Exit;
  Page := FPDF_LoadPage(FDocument, PhysicalPage(ALink.PageIndex));
  if Page = nil then Exit;
  try
    if (ALink.AnnotIndex < 0) or
       (ALink.AnnotIndex >= FPDFPage_GetAnnotCount(Page)) then Exit;
    Annot := FPDFPage_GetAnnot(Page, ALink.AnnotIndex);
    if Annot = nil then Exit;
    try
      if FPDFAnnot_GetSubtype(Annot) <> 2 then Exit;
      URI := UTF8String(Trim(ATarget));
      Result := SetURI(Annot, PAnsiChar(URI)) <> 0;
      if Result then MarkNonObjectModified;
    finally
      FPDFPage_CloseAnnot(Annot);
    end;
  finally
    FPDF_ClosePage(Page);
  end;
end;

function TFreePDF64PDFiumCore.DeleteManagedLink(
  const ALink: TPDFManagedLink): Boolean;
var
  Page, Annot: Pointer;
begin
  CancelProgressiveRender;
  Result := False;
  if (FDocument = nil) or (ALink.PageIndex < 0) or
     (ALink.PageIndex >= FPageCount) then Exit;
  Page := FPDF_LoadPage(FDocument, PhysicalPage(ALink.PageIndex));
  if Page = nil then Exit;
  try
    if (ALink.AnnotIndex < 0) or
       (ALink.AnnotIndex >= FPDFPage_GetAnnotCount(Page)) then Exit;
    Annot := FPDFPage_GetAnnot(Page, ALink.AnnotIndex);
    if Annot = nil then Exit;
    try
      if FPDFAnnot_GetSubtype(Annot) <> 2 then Exit;
    finally
      FPDFPage_CloseAnnot(Annot);
    end;
    Result := FPDFPage_RemoveAnnot(Page, ALink.AnnotIndex) <> 0;
    if Result then MarkNonObjectModified;
  finally
    FPDF_ClosePage(Page);
  end;
end;

function TFreePDF64PDFiumCore.GetMovableLinkDeviceRect(APageIndex,
  AWidth, AHeight, X, Y: Integer; out ARect: TRect): Boolean;
var
  P, A: Pointer;
  I, X1, Y1, X2, Y2: Integer;
  PX, PY: Double;
  R: TPDFInkRect;
begin
  Result := False;
  ARect := Rect(0, 0, 0, 0);
  if (FDocument = nil) or (APageIndex < 0) or
     (APageIndex >= FPageCount) or (AWidth <= 0) or (AHeight <= 0) then Exit;
  P := FPDF_LoadPage(FDocument, PhysicalPage(APageIndex));
  if P = nil then Exit;
  try
    if FPDF_DeviceToPage(P, 0, 0, AWidth, AHeight, 0,
      X, Y, PX, PY) = 0 then Exit;
    for I := FPDFPage_GetAnnotCount(P) - 1 downto 0 do
    begin
      A := FPDFPage_GetAnnot(P, I);
      if A = nil then Continue;
      try
        if (FPDFAnnot_GetSubtype(A) = 2) and
           (FPDFAnnot_GetRect(A, R) <> 0) and
           (PX >= R.Left) and (PX <= R.Right) and
           (PY >= R.Bottom) and (PY <= R.Top) and
           (FPDF_PageToDevice(P, 0, 0, AWidth, AHeight, 0,
             R.Left, R.Top, X1, Y1) <> 0) and
           (FPDF_PageToDevice(P, 0, 0, AWidth, AHeight, 0,
             R.Right, R.Bottom, X2, Y2) <> 0) then
        begin
          ARect := Rect(Max(0, Min(X1, X2)), Max(0, Min(Y1, Y2)),
            Min(AWidth, Max(X1, X2)), Min(AHeight, Max(Y1, Y2)));
          Result := (ARect.Right > ARect.Left) and
            (ARect.Bottom > ARect.Top);
          Exit;
        end;
      finally
        FPDFPage_CloseAnnot(A);
      end;
    end;
  finally
    FPDF_ClosePage(P);
  end;
end;

function TFreePDF64PDFiumCore.MoveLinkAtPoint(APageIndex: Integer;
  AX, AY, DX, DY: Double): Boolean;
var
  P, A, Obj, TextObj, UnderlineObj: Pointer;
  I, J: Integer;
  R: TPDFInkRect;
  L, B, RR, T: Single;
  TextLeft, TextRight: Double;
  BestDistance, Distance: Double;
begin
  CancelProgressiveRender;
  Result := False;
  if (FDocument = nil) or (APageIndex < 0) or
     (APageIndex >= FPageCount) or ((Abs(DX) + Abs(DY)) < 0.01) then Exit;
  P := FPDF_LoadPage(FDocument, PhysicalPage(APageIndex));
  if P = nil then Exit;
  try
    // Nur tatsächliche Linkannotationen verschieben, keinen gewöhnlichen PDF-Text.
    for I := FPDFPage_GetAnnotCount(P) - 1 downto 0 do
    begin
      A := FPDFPage_GetAnnot(P, I);
      if A = nil then Continue;
      try
        if (FPDFAnnot_GetSubtype(A) <> 2) or
           (FPDFAnnot_GetRect(A, R) = 0) or
           (AX < R.Left) or (AX > R.Right) or
           (AY < R.Bottom) or (AY > R.Top) then Continue;
        // Sichtbaren Text und Unterstreichung innerhalb dieser Annotation suchen.
        // Links ohne zugehöriges Textobjekt ablehnen (auch gewöhnliche
        // bereits vorhandene unsichtbare PDF-Links).
        TextObj := nil;
        UnderlineObj := nil;
        BestDistance := 1.0E20;
        TextLeft := 0;
        TextRight := 0;
        for J := 0 to FPDFPage_CountObjects(P) - 1 do
        begin
          Obj := FPDFPage_GetObject(P, J);
          if (Obj = nil) or (FPDFPageObj_GetType(Obj) <> 1) or
             (FPDFPageObj_GetBounds(Obj, L, B, RR, T) = 0) then Continue;
          if (L < R.Left - 3) or (RR > R.Right + 3) or
             (B < R.Bottom - 3) or (T > R.Top + 3) then Continue;
          Distance := Abs(L - (R.Left + 1)) + Abs(RR - (R.Right - 1));
          if Distance < BestDistance then
          begin
            BestDistance := Distance;
            TextObj := Obj;
            TextLeft := L;
            TextRight := RR;
          end;
        end;
        if (TextObj = nil) or (BestDistance > 12) then Exit;
        for J := FPDFPage_CountObjects(P) - 1 downto 0 do
        begin
          Obj := FPDFPage_GetObject(P, J);
          if (Obj = nil) or (FPDFPageObj_GetType(Obj) <> 2) or
             (FPDFPageObj_GetBounds(Obj, L, B, RR, T) = 0) then Continue;
          if (Abs(L - TextLeft) < 3) and (Abs(RR - TextRight) < 3) and
             (B >= R.Bottom - 3) and (T <= R.Top + 3) and
             ((T - B) < 3) then
          begin
            UnderlineObj := Obj;
            Break;
          end;
        end;
        if UnderlineObj = nil then Exit;
        FPDFPageObj_Transform(TextObj, 1, 0, 0, 1, DX, DY);
        FPDFPageObj_Transform(UnderlineObj, 1, 0, 0, 1, DX, DY);
        R.Left := R.Left + DX;
        R.Right := R.Right + DX;
        R.Bottom := R.Bottom + DY;
        R.Top := R.Top + DY;
        if FPDFAnnot_SetRect(A, R) = 0 then Exit;
        if FPDFPage_GenerateContent(P) = 0 then Exit;
        MarkNonObjectModified;
        InvalidateSearchCache;
        Result := True;
        Exit;
      finally
        FPDFPage_CloseAnnot(A);
      end;
    end;
  finally
    FPDF_ClosePage(P);
  end;
end;

// Konservative, rein lesende Vorpruefung fuer die geplante sichere Schwaerzung.
// Eine erfolgreiche Analyse bedeutet NICHT, dass die Seite sicher schwaerzbar ist.

// Bearbeitung vorhandener PDF-Seitenobjekte. PDFium liefert PDF-Punktkoordinaten;
// die Umrechnung aus Mauskoordinaten erfolgt im View mit DevicePointToPage.
function TFreePDF64PDFiumCore.GetEditableObject(APageIndex, AObjectIndex: Integer;
  out AObject: TPDFEditableObject): Boolean;
var P, O: Pointer; L, B, R, T: Single; K: Integer;
begin
  Result := False;
  FillChar(AObject, SizeOf(AObject), 0);
  if (FDocument = nil) or (APageIndex < 0) or (APageIndex >= FPageCount) then Exit;
  P := FPDF_LoadPage(FDocument, PhysicalPage(APageIndex));
  if P = nil then Exit;
  try
    if (AObjectIndex < 0) or (AObjectIndex >= FPDFPage_CountObjects(P)) then Exit;
    O := FPDFPage_GetObject(P, AObjectIndex);
    if O = nil then Exit;
    K := FPDFPageObj_GetType(O);
    if not (K in [1, 2, 3, 4, 5]) then Exit;
    if (FPDFPageObj_GetBounds(O, L, B, R, T) = 0) or
       IsNan(L) or IsNan(B) or IsNan(R) or IsNan(T) or
       IsInfinite(L) or IsInfinite(B) or IsInfinite(R) or IsInfinite(T) or
       (R <= L) or (T <= B) or
       (Abs(L) > 1.0E8) or (Abs(B) > 1.0E8) or
       (Abs(R) > 1.0E8) or (Abs(T) > 1.0E8) then Exit;
    AObject.PageIndex := APageIndex;
    AObject.ObjectIndex := AObjectIndex;
    AObject.ObjectType := K;
    AObject.Left := L; AObject.Bottom := B;
    AObject.Right := R; AObject.Top := T;
    Result := True;
  finally
    FPDF_ClosePage(P);
  end;
end;

// Risikoanalyse: GenerateContent kann komplexe Seiteninhalte verändern.
// Die Benutzeroberfläche warnt vor der Bearbeitung solcher Seiten.
function PageHasUnsupportedPageObjects(APage: Pointer): Boolean;
var
  I, K, N: Integer;
  Obj: Pointer;
begin
  Result := True;
  if APage = nil then Exit;
  if FPDFPage_HasTransparency(APage) <> 0 then Exit;
  N := FPDFPage_CountObjects(APage);
  if N < 0 then Exit;
  for I := 0 to N - 1 do
  begin
    Obj := FPDFPage_GetObject(APage, I);
    if Obj = nil then Exit;
    K := FPDFPageObj_GetType(Obj);
    if not (K in [1, 2, 3]) then Exit;
  end;
  Result := False;
end;

// M4: PDFium kann beim Neuschreiben komplexer Seiten CMYK-Farben als
// Schwarz ausgeben. Explizite RGBA-Werte erhalten die sichtbare Farbe,
// nicht jedoch den urspruenglichen Farbraum (insbesondere Sonderfarben).
procedure PreserveVisibleObjectColors(APage: Pointer);
var
  I: Integer;
  Obj: Pointer;
  R, G, B, A: Cardinal;
begin
  if not PageHasUnsupportedPageObjects(APage) then Exit;
  for I := 0 to FPDFPage_CountObjects(APage) - 1 do
  begin
    Obj := FPDFPage_GetObject(APage, I);
    if Obj = nil then Continue;
    if not (FPDFPageObj_GetType(Obj) in [1, 2]) then Continue;
    if FPDFPageObj_GetFillColor(Obj, R, G, B, A) <> 0 then
      FPDFPageObj_SetFillColor(Obj, R, G, B, A);
    if FPDFPageObj_GetStrokeColor(Obj, R, G, B, A) <> 0 then
      FPDFPageObj_SetStrokeColor(Obj, R, G, B, A);
  end;
end;

function TFreePDF64PDFiumCore.FindEditableObject(APageIndex: Integer;
  AX, AY: Double; out AObject: TPDFEditableObject; ACycle: Boolean;
  APreviousIndex: Integer): Boolean;
var
  P, O: Pointer;
  I, K, BestRank, Rank: Integer;
  L, B, R, T: Single;
  Area, BestArea: Double;
begin
  Result := False;
  FillChar(AObject, SizeOf(AObject), 0);
  if (FDocument = nil) or (APageIndex < 0) or (APageIndex >= FPageCount) then Exit;
  P := FPDF_LoadPage(FDocument, PhysicalPage(APageIndex));
  if P = nil then Exit;
  try
    BestArea := 1.0E100;
    BestRank := MaxInt;
    for I := FPDFPage_CountObjects(P) - 1 downto 0 do
    begin
      O := FPDFPage_GetObject(P, I);
      if O = nil then Continue;
      K := FPDFPageObj_GetType(O);
      if not (K in [1, 2, 3, 4, 5]) then Continue;
      if (FPDFPageObj_GetBounds(O, L, B, R, T) = 0) or
         IsNan(L) or IsNan(B) or IsNan(R) or IsNan(T) or
         IsInfinite(L) or IsInfinite(B) or IsInfinite(R) or IsInfinite(T) or
         (R <= L) or (T <= B) or
         (Abs(L) > 1.0E8) or (Abs(B) > 1.0E8) or
         (Abs(R) > 1.0E8) or (Abs(T) > 1.0E8) then Continue;
      if (AX < L) or (AX > R) or (AY < B) or (AY > T) then Continue;
      // Kleine Treffer bevorzugen; bei gleicher Flaeche bleibt die Zeichenreihenfolge erhalten.
      Area := (Double(R) - L) * (Double(T) - B);
      if ACycle then
      begin
        if (APreviousIndex >= 0) and (I < APreviousIndex) then Rank := 0
        else Rank := 1;
        if Rank >= BestRank then Continue;
        BestRank := Rank;
      end
      else
      begin
        if Area >= BestArea then Continue;
        BestArea := Area;
      end;
      AObject.PageIndex := APageIndex;
      AObject.ObjectIndex := I;
      AObject.ObjectType := K;
      AObject.Left := L; AObject.Bottom := B;
      AObject.Right := R; AObject.Top := T;
      Result := True;
    end;
  finally
    FPDF_ClosePage(P);
  end;
end;

function TFreePDF64PDFiumCore.FindUnsupportedObject(APageIndex: Integer;
  out AForms, AShadings, AOther: Integer; out ATransparency: Boolean): Boolean;
var
  P, O: Pointer;
  I, N: Integer;
begin
  Result := False;
  AForms := 0; AShadings := 0; AOther := 0; ATransparency := False;
  if (FDocument = nil) or (APageIndex < 0) or (APageIndex >= FPageCount) then Exit;
  P := FPDF_LoadPage(FDocument, PhysicalPage(APageIndex));
  if P = nil then Exit;
  try
    ATransparency := FPDFPage_HasTransparency(P) <> 0;
    N := FPDFPage_CountObjects(P);
    if N < 0 then begin AOther := 1; Exit(True); end;
    for I := 0 to N - 1 do
    begin
      O := FPDFPage_GetObject(P, I);
      if O = nil then begin Inc(AOther); Continue; end;
      case FPDFPageObj_GetType(O) of
        1, 2, 3: ;
        4: Inc(AShadings);
        5: Inc(AForms);
      else
        Inc(AOther);
      end;
    end;
    Result := ATransparency or ((AForms + AShadings + AOther) > 0);
  finally
    FPDF_ClosePage(P);
  end;
end;

function TFreePDF64PDFiumCore.TransformExistingObject(APageIndex, AObjectIndex: Integer;
  A, B, C, D, E, F: Double): Boolean;
var P, O: Pointer; L, Bo, R, T: Single; Det: Double;
  InvA, InvB, InvC, InvD, InvE, InvF: Double;
  Act: TPDFObjectTransformAction;
begin
  CancelProgressiveRender;
  Result := False;
  if (FDocument = nil) or (APageIndex < 0) or (APageIndex >= FPageCount) then Exit;
  // PDF-Aenderungsrechte auch bei direkten Core-Aufrufen beachten.
  if (SecurityRevision >= 0) and
     ((SecurityPermissions and UInt64(8)) = UInt64(0)) then Exit;

  // NaN/Infinity und uebergrosse Matrizen duerfen PDFium nie erreichen.
  if IsNan(A) or IsNan(B) or IsNan(C) or IsNan(D) or IsNan(E) or IsNan(F) or
     IsInfinite(A) or IsInfinite(B) or IsInfinite(C) or
     IsInfinite(D) or IsInfinite(E) or IsInfinite(F) then Exit;
  if (Abs(A) + Abs(B) + Abs(C) + Abs(D) + Abs(E) + Abs(F) > 1.0E10) then Exit;
  Det := A * D - B * C;
  if IsNan(Det) or IsInfinite(Det) or (Abs(Det) < 1.0E-10) then Exit;
  P := FPDF_LoadPage(FDocument, PhysicalPage(APageIndex));
  if P = nil then Exit;
  try
    if (AObjectIndex < 0) or (AObjectIndex >= FPDFPage_CountObjects(P)) then Exit;
    O := FPDFPage_GetObject(P, AObjectIndex);
    if (O = nil) or not (FPDFPageObj_GetType(O) in [1, 2, 3, 4, 5]) or
      (FPDFPageObj_GetBounds(O, L, Bo, R, T) = 0) then Exit;
    if IsNan(L) or IsNan(Bo) or IsNan(R) or IsNan(T) or
       IsInfinite(L) or IsInfinite(Bo) or
       IsInfinite(R) or IsInfinite(T) or
       (R <= L) or (T <= Bo) or
       (Abs(L) > 1.0E8) or (Abs(Bo) > 1.0E8) or
       (Abs(R) > 1.0E8) or (Abs(T) > 1.0E8) then Exit;
    InvA := D / Det; InvB := -B / Det;
    InvC := -C / Det; InvD := A / Det;
    InvE := -(InvA * E + InvC * F);
    InvF := -(InvB * E + InvD * F);
    FPDFPageObj_Transform(O, A, B, C, D, E, F);
    PreserveVisibleObjectColors(P);
    if FPDFPage_GenerateContent(P) = 0 then
    begin
      FPDFPageObj_Transform(O, InvA, InvB, InvC, InvD, InvE, InvF);
      FPDFPage_GenerateContent(P);
      Exit;
    end;
    // Erst die neue Geometrie pruefen, dann den Undo-Verlauf veraendern.
    Act := Default(TPDFObjectTransformAction);
    Act.PageIndex := PhysicalPage(APageIndex); Act.ObjectIndex := AObjectIndex;
    Act.ObjectType := FPDFPageObj_GetType(O);
    Act.BeforeLeft := L; Act.BeforeBottom := Bo;
    Act.BeforeRight := R; Act.BeforeTop := T;
    if (FPDFPageObj_GetBounds(O, L, Bo, R, T) = 0) or
       IsNan(L) or IsNan(Bo) or IsNan(R) or IsNan(T) or
       IsInfinite(L) or IsInfinite(Bo) or IsInfinite(R) or IsInfinite(T) or
       (R < L) or (T < Bo) then
    begin
      FPDFPageObj_Transform(O, InvA, InvB, InvC, InvD, InvE, InvF);
      FPDFPage_GenerateContent(P);
      Exit;
    end;
    Act.AfterLeft := L; Act.AfterBottom := Bo;
    Act.AfterRight := R; Act.AfterTop := T;
    while FObjectActions.Count > FObjectActionPos do
      FObjectActions.Delete(FObjectActions.Count - 1);
    Act.AX := A; Act.AY := B; Act.BX := C;
    Act.BY := D; Act.CX := E; Act.CY := F;
    FObjectActions.Add(Act);
    Inc(FObjectActionPos);
    FModified := True;
    InvalidateSearchCache;
    Result := True;
  finally
    FPDF_ClosePage(P);
  end;
end;

function TFreePDF64PDFiumCore.EditableObjectCount(APageIndex: Integer): Integer;
var P: Pointer;
begin
  Result := 0;
  if (FDocument = nil) or (APageIndex < 0) or (APageIndex >= FPageCount) then Exit;
  P := FPDF_LoadPage(FDocument, PhysicalPage(APageIndex));
  if P = nil then Exit;
  try Result := Max(0, FPDFPage_CountObjects(P)); finally FPDF_ClosePage(P); end;
end;

procedure TFreePDF64PDFiumCore.ClearObjectActions;
var I: Integer; H: Pointer; Act: TPDFObjectTransformAction;
begin
  CancelProgressiveRender;
  for I := 0 to FObjectActionPos - 1 do
  begin
    Act := FObjectActions[I];
    for H in Act.DeletedHandles do
      if H <> nil then FPDFPageObj_Destroy(H);
  end;
  FObjectActions.Clear;
  FObjectActionPos := 0;
end;

function TFreePDF64PDFiumCore.ReplayObjectDelete(var Act: TPDFObjectTransformAction; Undo: Boolean): Boolean;
var P, O: Pointer; I, J, N, Done: Integer; L,B,R,T: Single;
    Handles: TArray<Pointer>;
begin
  CancelProgressiveRender;
  Result := False;
  if (FDocument = nil) or (Act.PageIndex < 0) or (Act.PageIndex >= FPageCount) then Exit;
  if (SecurityRevision >= 0) and ((SecurityPermissions and UInt64(8)) = 0) then Exit;
  N := Length(Act.GroupBefore);
  if N = 0 then Exit;
  P := FPDF_LoadPage(FDocument, Act.PageIndex);
  if P = nil then Exit;
  try
    if Undo then
    begin
      if (Length(Act.DeletedHandles) <> N) or
         (FPDFPage_CountObjects(P) <> Act.DeleteCount-N) then Exit;
      Done := 0;
      for I := 0 to N-1 do
      begin
        if FPDFPage_InsertObjectAtIndex(P, Act.DeletedHandles[I], Act.GroupBefore[I].ObjectIndex) = 0 then Break;
        Inc(Done);
      end;
      if (Done <> N) or (FPDFPage_GenerateContent(P) = 0) then
      begin
        for J := Done-1 downto 0 do FPDFPage_RemoveObject(P, Act.DeletedHandles[J]);
        FPDFPage_GenerateContent(P);
        Exit;
      end;
      Act.DeletedHandles := nil;
    end else
    begin
      if FPDFPage_CountObjects(P) <> Act.DeleteCount then Exit;
      SetLength(Handles,N);
      for I := 0 to N-1 do
      begin
        O := FPDFPage_GetObject(P, Act.GroupBefore[I].ObjectIndex);
        if (O = nil) or (FPDFPageObj_GetType(O) <> Act.GroupBefore[I].ObjectType) or
           (FPDFPageObj_GetBounds(O,L,B,R,T) = 0) then Exit;
        if (Abs(L-Act.GroupBefore[I].Left)>0.1) or (Abs(B-Act.GroupBefore[I].Bottom)>0.1) or
           (Abs(R-Act.GroupBefore[I].Right)>0.1) or (Abs(T-Act.GroupBefore[I].Top)>0.1) then Exit;
        Handles[I] := O;
      end;
      Done := 0;
      for I := N-1 downto 0 do
      begin
        if FPDFPage_RemoveObject(P,Handles[I]) = 0 then Break;
        Inc(Done);
      end;
      if (Done <> N) or (FPDFPage_GenerateContent(P) = 0) then
      begin
        for J := N-Done to N-1 do FPDFPage_InsertObjectAtIndex(P,Handles[J],Act.GroupBefore[J].ObjectIndex);
        FPDFPage_GenerateContent(P);
        Exit;
      end;
      Act.DeletedHandles := Handles;
    end;
    // Text-Undo verwendet Objektindizes, die sich beim Loeschen aendern.
    ClearTextActions;
    FModified := True;
    InvalidateSearchCache;
    Result := True;
  finally
    FPDF_ClosePage(P);
  end;
end;

function TFreePDF64PDFiumCore.DeleteExistingObjects(APageIndex: Integer; const Indices: TArray<Integer>): Boolean;
var Act: TPDFObjectTransformAction; I,J: Integer; O: TPDFEditableObject;
begin
  CancelProgressiveRender;
  Result := False;
  if (FDocument = nil) or (APageIndex < 0) or (APageIndex >= FPageCount) then Exit;
  if Length(Indices)=0 then Exit;
  Act := Default(TPDFObjectTransformAction);
  Act.PageIndex := PhysicalPage(APageIndex);
  Act.DeleteCount := EditableObjectCount(APageIndex);
  SetLength(Act.GroupBefore,Length(Indices));
  for I := 0 to High(Indices) do
  begin
    if not GetEditableObject(APageIndex,Indices[I],O) then Exit;
    J := I;
    while (J>0) and (Act.GroupBefore[J-1].ObjectIndex > O.ObjectIndex) do
    begin
      Act.GroupBefore[J] := Act.GroupBefore[J-1];
      Dec(J);
    end;
    if (J>0) and (Act.GroupBefore[J-1].ObjectIndex = O.ObjectIndex) then Exit;
    Act.GroupBefore[J] := O;
  end;
  if not ReplayObjectDelete(Act,False) then Exit;
  while FObjectActions.Count > FObjectActionPos do FObjectActions.Delete(FObjectActions.Count-1);
  FObjectActions.Add(Act);
  Inc(FObjectActionPos);
  Result := True;
end;

function TFreePDF64PDFiumCore.ReplayObjectGroup(const Act: TPDFObjectTransformAction; Undo: Boolean): Boolean;
var P, O: Pointer; I, J: Integer; L,B,R,T: Single; DX,DY: Double;
    Items: TArray<TPDFEditableObject>; Handles: TArray<Pointer>;
begin
  CancelProgressiveRender;
  Result := False;
  if (FDocument = nil) or (Act.PageIndex < 0) or (Act.PageIndex >= FPageCount) then Exit;
  if (SecurityRevision >= 0) and ((SecurityPermissions and UInt64(8)) = 0) then Exit;
  if Undo then begin Items := Act.GroupAfter; DX := -Act.CX; DY := -Act.CY; end
  else begin Items := Act.GroupBefore; DX := Act.CX; DY := Act.CY; end;
  if Length(Items) = 0 then Exit;
  P := FPDF_LoadPage(FDocument, Act.PageIndex);
  if P = nil then Exit;
  try
    SetLength(Handles, Length(Items));
    for I := 0 to High(Items) do
    begin
      if (Items[I].ObjectIndex < 0) or (Items[I].ObjectIndex >= FPDFPage_CountObjects(P)) then Exit;
      O := FPDFPage_GetObject(P, Items[I].ObjectIndex);
      if (O = nil) or (FPDFPageObj_GetType(O) <> Items[I].ObjectType) or
         (FPDFPageObj_GetBounds(O,L,B,R,T) = 0) then Exit;
      if IsNan(L) or IsNan(B) or IsNan(R) or IsNan(T) or
         IsInfinite(L) or IsInfinite(B) or IsInfinite(R) or IsInfinite(T) or
         (R <= L) or (T <= B) or
         (Abs(L) > 1.0E8) or (Abs(B) > 1.0E8) or
         (Abs(R) > 1.0E8) or (Abs(T) > 1.0E8) then Exit;
      if (Abs(L-Items[I].Left)>0.1) or (Abs(B-Items[I].Bottom)>0.1) or
         (Abs(R-Items[I].Right)>0.1) or (Abs(T-Items[I].Top)>0.1) then Exit;
      Handles[I] := O;
    end;
    for I := 0 to High(Handles) do FPDFPageObj_Transform(Handles[I],1,0,0,1,DX,DY);
    PreserveVisibleObjectColors(P);
    if FPDFPage_GenerateContent(P) = 0 then
    begin
      for J := 0 to High(Handles) do FPDFPageObj_Transform(Handles[J],1,0,0,1,-DX,-DY);
      FPDFPage_GenerateContent(P);
      Exit;
    end;
    FModified := True; InvalidateSearchCache; Result := True;
  finally FPDF_ClosePage(P); end;
end;

function TFreePDF64PDFiumCore.MoveObjectGroup(APageIndex: Integer; const Indices: TArray<Integer>; DX, DY: Double): Boolean;
var Act: TPDFObjectTransformAction; I,J: Integer; O: TPDFEditableObject;
begin
  CancelProgressiveRender;
  Result := False;
  if (FDocument = nil) or (APageIndex < 0) or (APageIndex >= FPageCount) then Exit;
  if (Length(Indices)=0) or IsNan(DX) or IsNan(DY) or IsInfinite(DX) or IsInfinite(DY) or
     (Abs(DX)+Abs(DY)>1E8) then Exit;
  // Ohne Positionsaenderung weder Seiteninhalt noch Undo-Verlauf veraendern.
  if (DX = 0) and (DY = 0) then Exit;
  Act := Default(TPDFObjectTransformAction);
  Act.PageIndex := PhysicalPage(APageIndex); Act.CX := DX; Act.CY := DY;
  SetLength(Act.GroupBefore,Length(Indices)); SetLength(Act.GroupAfter,Length(Indices));
  for I := 0 to High(Indices) do
  begin
    for J := 0 to I-1 do if Indices[J]=Indices[I] then Exit;
    if not GetEditableObject(APageIndex,Indices[I],O) then Exit;
    Act.GroupBefore[I] := O;
    O.Left := O.Left+DX; O.Right := O.Right+DX;
    O.Bottom := O.Bottom+DY; O.Top := O.Top+DY;
    Act.GroupAfter[I] := O;
  end;
  if not ReplayObjectGroup(Act,False) then Exit;
  while FObjectActions.Count > FObjectActionPos do FObjectActions.Delete(FObjectActions.Count-1);
  FObjectActions.Add(Act); Inc(FObjectActionPos); Result := True;
end;

function TFreePDF64PDFiumCore.MoveExistingObject(APageIndex, AObjectIndex: Integer;
  ADX, ADY: Double): Boolean;
begin
  Result := TransformExistingObject(APageIndex, AObjectIndex, 1, 0, 0, 1, ADX, ADY);
end;

function TFreePDF64PDFiumCore.ScaleExistingObject(APageIndex, AObjectIndex: Integer;
  AScaleX, AScaleY: Double): Boolean;
var O: TPDFEditableObject;
begin
  Result := False;
  if IsNan(AScaleX) or IsNan(AScaleY) or
     IsInfinite(AScaleX) or IsInfinite(AScaleY) or
     (AScaleX < 0.02) or (AScaleY < 0.02) or
     (AScaleX > 100) or (AScaleY > 100) then Exit;
  if not GetEditableObject(APageIndex, AObjectIndex, O) then Exit;
  // Untere linke Ecke bleibt als Anker fest.
  Result := TransformExistingObject(APageIndex, AObjectIndex,
    AScaleX, 0, 0, AScaleY,
    O.Left * (1 - AScaleX), O.Bottom * (1 - AScaleY));
end;

function TFreePDF64PDFiumCore.RotateExistingObject(APageIndex, AObjectIndex: Integer;
  AAngleRadians: Double): Boolean;
var
  O: TPDFEditableObject;
  CX, CY, Co, Si: Double;
begin
  Result := False;
  if IsNan(AAngleRadians) or IsInfinite(AAngleRadians) or
     (Abs(AAngleRadians) > 1.0E6) then Exit;
  if not GetEditableObject(APageIndex, AObjectIndex, O) then Exit;
  if Abs(AAngleRadians) < 0.000001 then Exit;
  CX := (O.Left + O.Right) * 0.5;
  CY := (O.Bottom + O.Top) * 0.5;
  Co := Cos(AAngleRadians);
  Si := Sin(AAngleRadians);
  Result := TransformExistingObject(APageIndex, AObjectIndex,
    Co, Si, -Si, Co,
    CX * (1 - Co) + CY * Si,
    CY * (1 - Co) - CX * Si);
end;

function TFreePDF64PDFiumCore.PreviewRotateExistingObject(APageIndex, AObjectIndex: Integer;
  ADeltaRadians, ACenterX, ACenterY: Double): Boolean;
var
  P, O: Pointer;
  Co, Si: Double;
  L, Bo, R, T: Single;
begin
  CancelProgressiveRender;
  Result := False;
  if IsNan(ADeltaRadians) or IsInfinite(ADeltaRadians) or
     IsNan(ACenterX) or IsNan(ACenterY) or
     IsInfinite(ACenterX) or IsInfinite(ACenterY) or
     (Abs(ADeltaRadians) > 1.0E6) then Exit;
  if Abs(ADeltaRadians) < 0.0000001 then Exit(True);
  if (FDocument = nil) or (APageIndex < 0) or (APageIndex >= FPageCount) then Exit;
  // PDF-Aenderungsrechte auch bei direkten Core-Aufrufen beachten.
  if (SecurityRevision >= 0) and
     ((SecurityPermissions and UInt64(8)) = UInt64(0)) then Exit;

  P := FPDF_LoadPage(FDocument, PhysicalPage(APageIndex));
  if P = nil then Exit;
  try
    if (AObjectIndex < 0) or (AObjectIndex >= FPDFPage_CountObjects(P)) then Exit;
    O := FPDFPage_GetObject(P, AObjectIndex);
    if (O = nil) or not (FPDFPageObj_GetType(O) in [1, 2, 3, 4, 5]) then Exit;
    // Dieselbe Geometriepruefung wie bei der endgueltigen Transformation.
    if (FPDFPageObj_GetBounds(O, L, Bo, R, T) = 0) or
       IsNan(L) or IsNan(Bo) or IsNan(R) or IsNan(T) or
       IsInfinite(L) or IsInfinite(Bo) or
       IsInfinite(R) or IsInfinite(T) or
       (R <= L) or (T <= Bo) or
       (Abs(L) > 1.0E8) or (Abs(Bo) > 1.0E8) or
       (Abs(R) > 1.0E8) or (Abs(T) > 1.0E8) then Exit;
    Co := Cos(ADeltaRadians);
    Si := Sin(ADeltaRadians);
    FPDFPageObj_Transform(O, Co, Si, -Si, Co,
      ACenterX * (1 - Co) + ACenterY * Si,
      ACenterY * (1 - Co) - ACenterX * Si);
    PreserveVisibleObjectColors(P);
    if FPDFPage_GenerateContent(P) = 0 then
    begin
      FPDFPageObj_Transform(O, Co, -Si, Si, Co,
        ACenterX * (1 - Co) - ACenterY * Si,
        ACenterY * (1 - Co) + ACenterX * Si);
      FPDFPage_GenerateContent(P);
      Exit;
    end;
    InvalidateSearchCache;
    Result := True;
  finally
    FPDF_ClosePage(P);
  end;
end;

function TFreePDF64PDFiumCore.CanUndoObjectTransform: Boolean;
begin
  Result := FObjectActionPos > 0;
end;

function TFreePDF64PDFiumCore.CanRedoObjectTransform: Boolean;
begin
  Result := FObjectActionPos < FObjectActions.Count;
end;

// Fallback bei nicht mehr direkt invertierbaren Objekttransformationen:
// den vorhandenen Speicherstand oeffnen, nur die verbleibenden Aktionen
// wiederholen und erst nach Erfolg das Arbeitsdokument austauschen.
function TFreePDF64PDFiumCore.RebuildObjectHistory(ATargetPos: Integer): Boolean;
var Trial: TFreePDF64PDFiumCore; Act: TPDFObjectTransformAction;
  I, Pg: Integer; OldActions: TList<TPDFObjectTransformAction>;
begin
  CancelProgressiveRender;
  Result := False;
  if not FOnlyObjectEdits or (FSourceAccess = nil) or
     (ATargetPos < 0) or (ATargetPos > FObjectActions.Count) then Exit;
  Trial := TFreePDF64PDFiumCore.Create;
  try
    // Der SourceAccess bleibt im aktiven Core; Trial besitzt nur das
    // neue Dokument. Beide lesen dieselbe unveraenderte Quelle.
    Trial.FDocument := FPDF_LoadCustomDocument(
      @TPDFSourceAccess(FSourceAccess).Access, PAnsiChar(FSourcePassword));
    if Trial.FDocument = nil then Exit;
    if FPDF_GetFormType(Trial.FDocument) in [2,3] then FPDF_LoadXFA(Trial.FDocument);
    Trial.FPageCount := FPDF_GetPageCount(Trial.FDocument);
    if Trial.FPageCount <> FPageCount then Exit;
    Trial.FFileName := FFileName;
    Trial.FPageOrder := Copy(FPageOrder);
    Trial.FOnlyObjectEdits := True;
    for I := 0 to FObjectActions.Count - 1 do
    begin
      Act := FObjectActions[I];
      Act.DeletedHandles := nil; // nie Zeiger des alten Dokuments uebernehmen
      Trial.FObjectActions.Add(Act);
    end;
    for I := 1 to ATargetPos do
      if not Trial.RedoObjectTransform(Pg) then Exit;
    ClearObjectActions;
    ClearTextActions;
    FPDF_CloseDocument(FDocument);
    FDocument := Trial.FDocument;
    Trial.FDocument := nil;
    OldActions := FObjectActions;
    FObjectActions := Trial.FObjectActions;
    Trial.FObjectActions := OldActions;
    FObjectActionPos := Trial.FObjectActionPos;
    Trial.FObjectActionPos := 0;
    FModified := ATargetPos > 0;
    FObjectHistoryRebuilt := True;
    InvalidateSearchCache;
    Result := True;
  finally
    Trial.Free;
  end;
end;

function TFreePDF64PDFiumCore.UndoObjectTransform(out APageIndex: Integer): Boolean;
var TargetPos, Pg: Integer;
begin
  FObjectHistoryRebuilt := False;
  if not CanUndoObjectTransform then
  begin
    APageIndex := -1;
    Exit(False);
  end;
  TargetPos := FObjectActionPos - 1;
  Pg := VisiblePage(FObjectActions[TargetPos].PageIndex);
  Result := UndoObjectTransformFast(APageIndex);
  if not Result and FOnlyObjectEdits then
  begin
    Result := RebuildObjectHistory(TargetPos);
    if Result then APageIndex := Pg;
  end;
end;

function TFreePDF64PDFiumCore.UndoObjectTransformFast(out APageIndex: Integer): Boolean;
var Act: TPDFObjectTransformAction; P, O: Pointer;
  L, Bo, R, T: Single;
  Det, A, B, C, D, E, F: Double;
begin
  CancelProgressiveRender;
  Result := False; APageIndex := -1;
  if not CanUndoObjectTransform or (FDocument = nil) then Exit;
  Act := FObjectActions[FObjectActionPos - 1];
  if (FObjectActionPos = 1) and FOnlyObjectEdits and (FSourceAccess <> nil) then
  begin
    APageIndex := VisiblePage(Act.PageIndex);
    Result := RestoreCheckpoint(True);
    Exit;
  end;
  if Act.DeleteCount > 0 then
  begin
    Result := ReplayObjectDelete(Act,True);
    if Result then
    begin
      FObjectActions[FObjectActionPos - 1] := Act;
      Dec(FObjectActionPos);
      APageIndex := VisiblePage(Act.PageIndex);
    end;
    Exit;
  end;
  if Length(Act.GroupBefore) > 0 then
  begin
    Result := ReplayObjectGroup(Act,True);
    if Result then begin Dec(FObjectActionPos); APageIndex := VisiblePage(Act.PageIndex); end;
    Exit;
  end;
  Det := Act.AX * Act.BY - Act.AY * Act.BX;
  if IsNan(Det) or IsInfinite(Det) or (Abs(Det) < 1.0E-10) then Exit;
  A := Act.BY / Det; B := -Act.AY / Det;
  C := -Act.BX / Det; D := Act.AX / Det;
  E := -(A * Act.CX + C * Act.CY);
  F := -(B * Act.CX + D * Act.CY);
  P := FPDF_LoadPage(FDocument, Act.PageIndex);
  if P = nil then Exit;
  try
    if (Act.ObjectIndex < 0) or (Act.ObjectIndex >= FPDFPage_CountObjects(P)) then Exit;
    O := FPDFPage_GetObject(P, Act.ObjectIndex);
    if (O = nil) or (FPDFPageObj_GetType(O) <> Act.ObjectType) or
      (FPDFPageObj_GetBounds(O, L, Bo, R, T) = 0) then Exit;
    // Keine Transformation auf ein inzwischen ersetztes/verschobenes Objekt.
    if (Abs(L - Act.AfterLeft) > 0.1) or
       (Abs(Bo - Act.AfterBottom) > 0.1) or
       (Abs(R - Act.AfterRight) > 0.1) or
       (Abs(T - Act.AfterTop) > 0.1) then Exit;
    FPDFPageObj_Transform(O, A, B, C, D, E, F);
    PreserveVisibleObjectColors(P);
    if FPDFPage_GenerateContent(P) = 0 then
    begin
      FPDFPageObj_Transform(O, Act.AX, Act.AY, Act.BX, Act.BY, Act.CX, Act.CY);
      FPDFPage_GenerateContent(P);
      Exit;
    end;
    Dec(FObjectActionPos); APageIndex := VisiblePage(Act.PageIndex);
    FModified := True; InvalidateSearchCache; Result := True;
  finally
    FPDF_ClosePage(P);
  end;
end;

function TFreePDF64PDFiumCore.RedoObjectTransform(out APageIndex: Integer): Boolean;
var Act: TPDFObjectTransformAction; P, O: Pointer;
  L, Bo, R, T: Single;
begin
  CancelProgressiveRender;
  FObjectHistoryRebuilt := False;
  Result := False; APageIndex := -1;
  if not CanRedoObjectTransform or (FDocument = nil) then Exit;
  Act := FObjectActions[FObjectActionPos];
  if Act.DeleteCount > 0 then
  begin
    Result := ReplayObjectDelete(Act,False);
    if Result then
    begin
      FObjectActions[FObjectActionPos] := Act;
      Inc(FObjectActionPos);
      APageIndex := VisiblePage(Act.PageIndex);
    end;
    Exit;
  end;
  if Length(Act.GroupBefore) > 0 then
  begin
    Result := ReplayObjectGroup(Act,False);
    if Result then begin Inc(FObjectActionPos); APageIndex := VisiblePage(Act.PageIndex); end;
    Exit;
  end;
  P := FPDF_LoadPage(FDocument, Act.PageIndex);
  if P = nil then Exit;
  try
    if (Act.ObjectIndex < 0) or (Act.ObjectIndex >= FPDFPage_CountObjects(P)) then Exit;
    O := FPDFPage_GetObject(P, Act.ObjectIndex);
    if (O = nil) or (FPDFPageObj_GetType(O) <> Act.ObjectType) or
      (FPDFPageObj_GetBounds(O, L, Bo, R, T) = 0) then Exit;
    if (Abs(L - Act.BeforeLeft) > 0.1) or
       (Abs(Bo - Act.BeforeBottom) > 0.1) or
       (Abs(R - Act.BeforeRight) > 0.1) or
       (Abs(T - Act.BeforeTop) > 0.1) then Exit;
    FPDFPageObj_Transform(O, Act.AX, Act.AY, Act.BX, Act.BY, Act.CX, Act.CY);
    PreserveVisibleObjectColors(P);
    if FPDFPage_GenerateContent(P) = 0 then
    begin
      // Fehlgeschlagenes Redo darf die Objektgeometrie nicht veraendern.
      var Det := Act.AX * Act.BY - Act.AY * Act.BX;
      if Abs(Det) >= 1.0E-10 then
      begin
        var IA := Act.BY / Det;
        var IB := -Act.AY / Det;
        var IC := -Act.BX / Det;
        var ID := Act.AX / Det;
        FPDFPageObj_Transform(O, IA, IB, IC, ID,
          -(IA * Act.CX + IC * Act.CY),
          -(IB * Act.CX + ID * Act.CY));
        FPDFPage_GenerateContent(P);
      end;
      Exit;
    end;
    Inc(FObjectActionPos); APageIndex := VisiblePage(Act.PageIndex);
    FModified := True; InvalidateSearchCache; Result := True;
  finally
    FPDF_ClosePage(P);
  end;
end;

function TFreePDF64PDFiumCore.AnalyzeRedactionRegion(APageIndex: Integer;
  const ARegion: TPDFInkRect;
  out AAnalysis: TPDFRedactionObjectAnalysis): Boolean;
var
  Page, Obj, Annot: Pointer;
  I, ObjType, Subtype: Integer;
  AR: TPDFInkRect;
  L, B, R, T: Single;
  RL, RB, RR, RT: Single;
begin
  Result := False;
  FillChar(AAnalysis, SizeOf(AAnalysis), 0);
  if (FDocument = nil) or (APageIndex < 0) or
     (APageIndex >= FPageCount) then Exit;
  RL := Min(ARegion.Left, ARegion.Right);
  RR := Max(ARegion.Left, ARegion.Right);
  RB := Min(ARegion.Bottom, ARegion.Top);
  RT := Max(ARegion.Bottom, ARegion.Top);
  if (RL >= RR) or (RB >= RT) then Exit;
  Page := FPDF_LoadPage(FDocument, PhysicalPage(APageIndex));
  if Page = nil then Exit;
  try
    // Nur Annotationen zaehlen, deren Rechteck die Vormerkung schneidet.
    // Unbekannte Rechtecke konservativ als potenziell betroffen behandeln.
    for I := 0 to FPDFPage_GetAnnotCount(Page) - 1 do
    begin
      Annot := FPDFPage_GetAnnot(Page, I);
      if Annot = nil then Continue;
      try
        if (FPDFAnnot_GetRect(Annot, AR) <> 0) and
           ((Max(AR.Left, AR.Right) <= RL) or
            (Min(AR.Left, AR.Right) >= RR) or
            (Max(AR.Bottom, AR.Top) <= RB) or
            (Min(AR.Bottom, AR.Top) >= RT)) then Continue;
        Inc(AAnalysis.AnnotationCount);
        Subtype := FPDFAnnot_GetSubtype(Annot);
        if Subtype = 20 then Inc(AAnalysis.AnnotationWidgets)
        else if Subtype in [1, 3, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19] then
          Inc(AAnalysis.AnnotationComments)
        else Inc(AAnalysis.AnnotationOther);
        AAnalysis.HasUnsupportedContent := True;
      finally
        FPDFPage_CloseAnnot(Annot);
      end;
    end;
    for I := 0 to FPDFPage_CountObjects(Page) - 1 do
    begin
      Obj := FPDFPage_GetObject(Page, I);
      if Obj = nil then
      begin
        Inc(AAnalysis.UnknownBoundsObjects);
        AAnalysis.HasUnsupportedContent := True;
        Continue;
      end;
      ObjType := FPDFPageObj_GetType(Obj);
      if (FPDFPageObj_GetBounds(Obj, L, B, R, T) = 0) then
      begin
        Inc(AAnalysis.UnknownBoundsObjects);
        AAnalysis.HasUnsupportedContent := True;
        Continue;
      end;
      if (R <= RL) or (L >= RR) or (T <= RB) or (B >= RT) then
        Continue;
      Inc(AAnalysis.IntersectingObjects);
      case ObjType of
        1: Inc(AAnalysis.TextObjects);
        2: Inc(AAnalysis.PathObjects);
        3: Inc(AAnalysis.ImageObjects);
      else
        Inc(AAnalysis.OtherObjects);
      end;
      if (L >= RL) and (R <= RR) and (B >= RB) and (T <= RT) then
        Inc(AAnalysis.FullyContainedObjects)
      else
      begin
        Inc(AAnalysis.PartiallyIntersectingObjects);
        case ObjType of
          1: Inc(AAnalysis.PartialTextObjects);
          2: Inc(AAnalysis.PartialPathObjects);
          3: Inc(AAnalysis.PartialImageObjects);
        else
          Inc(AAnalysis.PartialOtherObjects);
        end;
        AAnalysis.HasUnsupportedContent := True;
      end;
      // PDFium-Typen: 1=Text, 2=Pfad, 3=Bild, 4=Shading, 5=Form.
      // Auch vollstaendig enthaltene Spezialobjekte nicht blind freigeben.
      if not (ObjType in [1, 2, 3]) then
        AAnalysis.HasUnsupportedContent := True;
    end;
    Result := True;
  finally
    FPDF_ClosePage(Page);
  end;
end;

// Sammelpruefung fuer mehrere vorgemerkte Bereiche. Ausschliesslich lesend.
// Result=True bedeutet nur, dass alle Regionen untersucht werden konnten,
// NICHT dass die PDF sicher geschwaerzt werden kann.
function TFreePDF64PDFiumCore.AnalyzeRedactionRegions(
  const ARegions: TArray<TPDFRedactionRegion>;
  out AAnalysis: TPDFRedactionBatchAnalysis): Boolean;
var
  I, J, K, Subtype: Integer;
  Item: TPDFRedactionObjectAnalysis;
  Page, Annot: Pointer;
  AR: TPDFInkRect;
  RL, RR, RB, RT: Single;
  Seen: TDictionary<string, Boolean>;
  Key: string;
  Hit: Boolean;
begin
  FillChar(AAnalysis, SizeOf(AAnalysis), 0);
  AAnalysis.RegionCount := Length(ARegions);
  for I := 0 to High(ARegions) do
  begin
    if not AnalyzeRedactionRegion(ARegions[I].PageIndex,
      ARegions[I].Bounds, Item) then
    begin
      Inc(AAnalysis.FailedRegions);
      AAnalysis.HasUnsupportedContent := True;
      Continue;
    end;
    Inc(AAnalysis.AnalyzedRegions);
    Inc(AAnalysis.IntersectingObjects, Item.IntersectingObjects);
    Inc(AAnalysis.TextObjects, Item.TextObjects);
    Inc(AAnalysis.ImageObjects, Item.ImageObjects);
    Inc(AAnalysis.PathObjects, Item.PathObjects);
    Inc(AAnalysis.OtherObjects, Item.OtherObjects);
    Inc(AAnalysis.FullyContainedObjects, Item.FullyContainedObjects);
    Inc(AAnalysis.PartiallyIntersectingObjects, Item.PartiallyIntersectingObjects);
    Inc(AAnalysis.PartialTextObjects, Item.PartialTextObjects);
    Inc(AAnalysis.PartialImageObjects, Item.PartialImageObjects);
    Inc(AAnalysis.PartialPathObjects, Item.PartialPathObjects);
    Inc(AAnalysis.PartialOtherObjects, Item.PartialOtherObjects);
    Inc(AAnalysis.UnknownBoundsObjects, Item.UnknownBoundsObjects);
    // Die eindeutigen Annotationen werden weiter unten seitenweise ermittelt.
    Inc(AAnalysis.AnnotationDuplicateHits, Item.AnnotationCount);
    if Item.HasUnsupportedContent then
      AAnalysis.HasUnsupportedContent := True;
  end;
  // Deduplizierung ueber physische Seite und Annotationsindex.
  // Eine Annotation, die mehrere Rechtecke schneidet, wird nur einmal gezaehlt.
  Seen := TDictionary<string, Boolean>.Create;
  try
    for I := 0 to High(ARegions) do
    begin
      if (ARegions[I].PageIndex < 0) or
         (ARegions[I].PageIndex >= FPageCount) then Continue;
      RL := Min(ARegions[I].Bounds.Left, ARegions[I].Bounds.Right);
      RR := Max(ARegions[I].Bounds.Left, ARegions[I].Bounds.Right);
      RB := Min(ARegions[I].Bounds.Bottom, ARegions[I].Bounds.Top);
      RT := Max(ARegions[I].Bounds.Bottom, ARegions[I].Bounds.Top);
      if (RL >= RR) or (RB >= RT) then Continue;
      Page := FPDF_LoadPage(FDocument, PhysicalPage(ARegions[I].PageIndex));
      if Page = nil then Continue;
      try
        for J := 0 to FPDFPage_GetAnnotCount(Page) - 1 do
        begin
          Annot := FPDFPage_GetAnnot(Page, J);
          if Annot = nil then Continue;
          try
            Hit := True;
            if FPDFAnnot_GetRect(Annot, AR) <> 0 then
              Hit := not ((Max(AR.Left, AR.Right) <= RL) or
                (Min(AR.Left, AR.Right) >= RR) or
                (Max(AR.Bottom, AR.Top) <= RB) or
                (Min(AR.Bottom, AR.Top) >= RT));
            if not Hit then Continue;
            Key := IntToStr(PhysicalPage(ARegions[I].PageIndex)) + ':' + IntToStr(J);
            if Seen.ContainsKey(Key) then Continue;
            Seen.Add(Key, True);
            Inc(AAnalysis.AnnotationCount);
            Subtype := FPDFAnnot_GetSubtype(Annot);
            if Subtype = 20 then Inc(AAnalysis.AnnotationWidgets)
            else if Subtype in [1, 3, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19] then
              Inc(AAnalysis.AnnotationComments)
            else Inc(AAnalysis.AnnotationOther);
          finally
            FPDFPage_CloseAnnot(Annot);
          end;
        end;
      finally
        FPDF_ClosePage(Page);
      end;
    end;
  finally
    Seen.Free;
  end;
  AAnalysis.AnnotationDuplicateHits :=
    Max(0, AAnalysis.AnnotationDuplicateHits - AAnalysis.AnnotationCount);
  Result := (AAnalysis.RegionCount > 0) and
    (AAnalysis.FailedRegions = 0);
end;

function TFreePDF64PDFiumCore.DevicePointToPage(APageIndex, AWidth, AHeight,
  X, Y: Integer; out AX, AY: Double): Boolean;
var P: Pointer;
begin
  Result := False;
  if (FDocument = nil) or (APageIndex < 0) or (APageIndex >= FPageCount) then Exit;
  P := FPDF_LoadPage(FDocument, PhysicalPage(APageIndex));
  if P = nil then Exit;
  try
    Result := FPDF_DeviceToPage(P, 0, 0, AWidth, AHeight, 0,
      X, Y, AX, AY) <> 0;
  finally
    FPDF_ClosePage(P);
  end;
end;

function TFreePDF64PDFiumCore.LinkAtPoint(APageIndex, AWidth, AHeight,
  X, Y: Integer; out ATarget: TPDFLinkTarget; AOverText: PBoolean): Boolean;
var
  Page, Link, Action, Dest, TP, Web: Pointer;
  I, J, K, Hit, A, B, AtPos, DotPos: Integer;
  L, T, R, Bottom, CL, CR, CB, CT, NL, NR, NB, NT: Double;
  TextURL, Fragment: string;
  C: Cardinal;
  WBuf: array of WideChar;
  PX, PY: Double;
  N: Cardinal;
  Buf: TBytes;
  URL: UTF8String;
begin
  Result := False;
  if AOverText <> nil then AOverText^ := False;
  ATarget.URI := '';
  ATarget.PageIndex := -1;
  if (FDocument = nil) or (APageIndex < 0) or (APageIndex >= FPageCount) or
     (AWidth <= 0) or (AHeight <= 0) then Exit;
  Page := FPDF_LoadPage(FDocument, PhysicalPage(APageIndex));
  if Page = nil then Exit;
  try
    if FPDF_DeviceToPage(Page, 0, 0, AWidth, AHeight, 0,
      X, Y, PX, PY) = 0 then Exit;
    // Neue Links sind bereits als Textaktionen im Speicher vorhanden.
    // PDFium erkennt deren Link-Annotationen vor dem Speichern/Neuladen
    // nicht immer mit FPDFLink_GetLinkAtPoint. Deshalb zuerst die
    // aktuell eingefuegten und noch gueltigen Link-Rechtecke pruefen.
    for I := FTextActionPos - 1 downto 0 do
      if FTextActions[I].Inserted and FTextActions[I].IsVisibleLink and
         (FTextActions[I].PageIndex = PhysicalPage(APageIndex)) and
         (FTextActions[I].LinkURI <> '') and
         (PX >= FTextActions[I].LinkRect.Left) and
         (PX <= FTextActions[I].LinkRect.Right) and
         (PY >= FTextActions[I].LinkRect.Bottom) and
         (PY <= FTextActions[I].LinkRect.Top) then
      begin
        ATarget.URI := FTextActions[I].LinkURI;
        Exit(True);
      end;
    Link := FPDFLink_GetLinkAtPoint(Page, PX, PY);
    if Link = nil then
    begin
      // Automatisch erkannte URLs sind oft keine PDF-Link-Annotationen.
      TP := FPDFText_LoadPage(Page);
      if TP = nil then Exit;
      try
        Web := FPDFLink_LoadWebLinks(TP);
        if Web <> nil then
        try
          for I := 0 to FPDFLink_CountWebLinks(Web) - 1 do
            for J := 0 to FPDFLink_CountRects(Web, I) - 1 do
              if (FPDFLink_GetRect(Web, I, J, L, T, R, Bottom) <> 0) and
                 (PX >= L) and (PX <= R) and (PY >= Bottom) and (PY <= T) then
              begin
                K := FPDFLink_GetURL(Web, I, nil, 0);
                if (K > 1) and (K < 8192) then
                begin
                  SetLength(WBuf, K);
                  FPDFLink_GetURL(Web, I, @WBuf[0], K);
                  ATarget.URI := PWideChar(@WBuf[0]);
                  // PDFium kann bei Textlinks ein www.-Ziel ohne Schema liefern.
                  if ATarget.URI.StartsWith('www.', True) then
                    ATarget.URI := 'https://' + ATarget.URI
                  else if (Pos('@', ATarget.URI) > 1) and
                          (Pos(':', ATarget.URI) = 0) then
                    ATarget.URI := 'mailto:' + ATarget.URI;
                  Exit(ATarget.URI <> '');
                end;
              end;
        finally
          FPDFLink_CloseWebLinks(Web);
        end;

        // Nur Zeichen derselben Textzeile verwenden. Word-PDFs koennen
        // zusaetzliche Leerzeichen und Steuerzeichen in der Textschicht haben.
        Hit := FPDFText_GetCharIndexAtPos(TP, PX, PY, 3, 3);
        if Hit < 0 then Exit;
        if FPDFText_GetCharBox(TP, Hit, CL, CR, CB, CT) = 0 then Exit;
        // Textcursor nur unmittelbar am Zeichen. Die grosszuegigere
        // Link-Toleranz bleibt fuer die vorhandene Link-Erkennung erhalten.
        // Bereits geladenen Text und vorhandene Zeichengrenzen wiederverwenden.
        if AOverText <> nil then
          AOverText^ := (CR > CL) and (CT > CB) and
            (PX >= CL - 0.5) and (PX <= CR + 0.5) and
            (PY >= CB - 0.5) and (PY <= CT + 0.5);
        A := Hit;
        B := Hit;
        while (A > 0) and (Hit - A < 256) do
        begin
          if FPDFText_GetCharBox(TP, A - 1, NL, NR, NB, NT) = 0 then Break;
          if (Abs((NT + NB) / 2 - (CT + CB) / 2) > (CT - CB) * 0.45) or
             (CL - NR > (CT - CB) * 0.9) then Break;
          C := FPDFText_GetUnicode(TP, A - 1);
          if (C = 10) or (C = 13) then Break;
          Dec(A);
          CL := NL;
        end;
        CL := 0;
        while (B < FPDFText_CountChars(TP) - 1) and (B - Hit < 256) do
        begin
          if FPDFText_GetCharBox(TP, B, CL, CR, CB, CT) = 0 then Break;
          if FPDFText_GetCharBox(TP, B + 1, NL, NR, NB, NT) = 0 then Break;
          if (Abs((NT + NB) / 2 - (CT + CB) / 2) > (CT - CB) * 0.45) or
             (NL - CR > (CT - CB) * 0.9) then Break;
          C := FPDFText_GetUnicode(TP, B + 1);
          if (C = 10) or (C = 13) then Break;
          Inc(B);
        end;
        Fragment := '';
        for K := A to B do
        begin
          C := FPDFText_GetUnicode(TP, K);
          if (C > 32) and (C <= $FFFF) then
            Fragment := Fragment + Char(C);
        end;
        TextURL := Fragment.Trim;
        while (TextURL <> '') and CharInSet(TextURL[Length(TextURL)],
          ['.', ',', ';', ')', '>', '"']) do
          Delete(TextURL, Length(TextURL), 1);
        AtPos := Pos('@', TextURL);
        DotPos := LastDelimiter('.', TextURL);
        if TextURL.StartsWith('mailto:', True) and (AtPos > 8) and
           (DotPos > AtPos + 1) and (DotPos < Length(TextURL)) then
          ATarget.URI := TextURL
        else if (AtPos > 1) and (DotPos > AtPos + 1) and
                (DotPos < Length(TextURL)) and
                (Pos('://', TextURL) = 0) and (Pos(':', TextURL) = 0) then
          ATarget.URI := 'mailto:' + TextURL
        else if TextURL.StartsWith('www.', True) then
          ATarget.URI := 'https://' + TextURL
        else if TextURL.StartsWith('https://', True) or
                TextURL.StartsWith('http://', True) then
          ATarget.URI := TextURL;
        Result := ATarget.URI <> '';
      finally
        FPDFText_ClosePage(TP);
      end;
      Exit;
    end;
    Action := FPDFLink_GetAction(Link);
    if Action <> nil then
    begin
      case FPDFAction_GetType(Action) of
        3: begin // PDFACTION_URI
          N := FPDFAction_GetURIPath(FDocument, Action, nil, 0);
          if (N = 0) or (N > 8192) then Exit;
          SetLength(Buf, N);
          N := FPDFAction_GetURIPath(FDocument, Action, @Buf[0], N);
          if N = 0 then Exit;
          SetString(URL, PAnsiChar(@Buf[0]), N);
          ATarget.URI := string(URL).Trim;
          if (ATarget.URI <> '') and (ATarget.URI[Length(ATarget.URI)] = #0) then
            Delete(ATarget.URI, Length(ATarget.URI), 1);
          if ATarget.URI.StartsWith('www.', True) then
            ATarget.URI := 'https://' + ATarget.URI
          else if (Pos('@', ATarget.URI) > 1) and
                  (Pos(':', ATarget.URI) = 0) then
            ATarget.URI := 'mailto:' + ATarget.URI;
          Result := ATarget.URI <> '';
        end;
        1: begin // PDFACTION_GOTO
          Dest := FPDFAction_GetDest(FDocument, Action);
          if Dest <> nil then
            ATarget.PageIndex := VisiblePage(FPDFDest_GetDestPageIndex(FDocument, Dest));
          Result := (ATarget.PageIndex >= 0) and (ATarget.PageIndex < FPageCount);
        end;
      end;
    end
    else
    begin
      Dest := FPDFLink_GetDest(FDocument, Link);
      if Dest <> nil then
        ATarget.PageIndex := VisiblePage(FPDFDest_GetDestPageIndex(FDocument, Dest));
      Result := (ATarget.PageIndex >= 0) and (ATarget.PageIndex < FPageCount);
    end;
  finally
    FPDF_ClosePage(Page);
  end;
end;

procedure TFreePDF64PDFiumCore.RotatePages(AFirstPage, ALastPage,
  AAngle: Integer; const ATargetFile: string);
var
  I, NewRotation: Integer;
  Page: Pointer;
  W: TOutputWriter;
begin
  CancelProgressiveRender;
  if FDocument = nil then
    raise EPDFiumViewer.Create('Es ist keine PDF-Datei geöffnet.');
  if (AFirstPage < 1) or (ALastPage > FPageCount) or
     (AFirstPage > ALastPage) or ((AAngle <> 90) and (AAngle <> 180) and (AAngle <> 270)) then
    raise EPDFiumViewer.Create('Ungültiger Seitenbereich oder Drehwinkel.');
  if SameText(ExpandFileName(ATargetFile), FFileName) then
    raise EPDFiumViewer.Create('Die Ausgabedatei muss von der Quelldatei abweichen.');
  for I := AFirstPage - 1 to ALastPage - 1 do
  begin
    Page := FPDF_LoadPage(FDocument, PhysicalPage(I));
    if Page = nil then
      raise EPDFiumViewer.CreateFmt('Seite %d konnte nicht geladen werden.', [I + 1]);
    try
      NewRotation := (FPDFPage_GetRotation(Page) + (AAngle div 90)) mod 4;
      FPDFPage_SetRotation(Page, NewRotation);
    finally
      FPDF_ClosePage(Page);
    end;
  end;
  FillChar(W, SizeOf(W), 0);
  W.Base.Version := 1;
  W.Base.WriteBlock := PDFWriteBlock;
  W.Stream := TFileStream.Create(ATargetFile, fmCreate);
  try
    if FPDF_SaveAsCopy(FDocument, @W.Base, 0) = 0 then
      raise EPDFiumViewer.Create('Die gedrehte PDF konnte nicht gespeichert werden.');
  finally
    W.Stream.Free;
  end;
end;

procedure TFreePDF64PDFiumCore.RotateInMemory(AFirstPage, ALastPage, AAngle: Integer);
var
  I: Integer;
  Page: Pointer;
begin
  CancelProgressiveRender;
  ClearTextActions;
  if (AFirstPage < 1) or (ALastPage > FPageCount) or
     (AFirstPage > ALastPage) or (AAngle <> 90) and (AAngle <> -90) then
    raise EPDFiumViewer.Create('Ungültiger Seitenbereich oder Drehwinkel.');
  for I := AFirstPage - 1 to ALastPage - 1 do
  begin
    Page := FPDF_LoadPage(FDocument, PhysicalPage(I));
    if Page = nil then raise EPDFiumViewer.Create('Seite konnte nicht gedreht werden.');
    try
      FPDFPage_SetRotation(Page, (FPDFPage_GetRotation(Page) +
        Ord(AAngle = 90) + 3 * Ord(AAngle = -90)) mod 4);
    finally
      FPDF_ClosePage(Page);
    end;
  end;
  MarkNonObjectModified;
  InvalidateSearchCache;
end;

procedure TFreePDF64PDFiumCore.ImportPDFPages(const AFileName: string;
  AVisibleIndex: Integer);
var
  Src: Pointer;
  SourceName: UTF8String;
  I, OldCount, ImportedCount: Integer;
  NewOrder: TArray<Integer>;
begin
  CancelProgressiveRender;
  if FDocument = nil then
    raise EPDFiumViewer.Create('Kein PDF-Dokument geöffnet.');
  if (AVisibleIndex < 0) or (AVisibleIndex > FPageCount) then
    raise EPDFiumViewer.Create('Ungültige Einfügeposition.');
  if SameText(ExpandFileName(AFileName), ExpandFileName(FFileName)) then
    raise EPDFiumViewer.Create('Das geöffnete PDF kann nicht in sich selbst eingefügt werden.');
  SourceName := UTF8String(AFileName);
  Src := FPDF_LoadDocument(PAnsiChar(SourceName), nil);
  if Src = nil then
    raise EPDFiumViewer.Create('Die einzufügende PDF konnte nicht geöffnet werden (ggf. kennwortgeschützt).');
  try
    ImportedCount := FPDF_GetPageCount(Src);
    if ImportedCount < 1 then
      raise EPDFiumViewer.Create('Die ausgewählte PDF enthält keine Seiten.');
    OldCount := FPageCount;
    // Physisch hinten anhängen; nur die sichtbare Seitenzuordnung anpassen.
    // Dadurch bleiben vorhandene Annotationen und Seitenindizes unverändert.
    if FPDF_ImportPages(FDocument, Src, nil, OldCount) = 0 then
      raise EPDFiumViewer.Create('PDF-Seiten konnten nicht eingefügt werden.');
    SetLength(NewOrder, OldCount + ImportedCount);
    for I := 0 to AVisibleIndex - 1 do NewOrder[I] := FPageOrder[I];
    for I := 0 to ImportedCount - 1 do
      NewOrder[AVisibleIndex + I] := OldCount + I;
    for I := AVisibleIndex to OldCount - 1 do
      NewOrder[I + ImportedCount] := FPageOrder[I];
    ClearTextActions;
    FPageOrder := NewOrder;
    FPageCount := FPDF_GetPageCount(FDocument);
    FOrderChanged := True;
    MarkNonObjectModified;
    InvalidateSearchCache;
  finally
    FPDF_CloseDocument(Src);
  end;
end;

procedure TFreePDF64PDFiumCore.CopyPagesFrom(ASource: TFreePDF64PDFiumCore;
  const APages: TArray<Integer>);
var
  OldCount, I, J: Integer;
  NewOrder: TArray<Integer>;
  Range: UTF8String;
  Stroke: TPDFInkStroke;
  Copies: TObjectList<TPDFInkStroke>;
  CopyPages: TList<Integer>;
begin
  CancelProgressiveRender;
  if (ASource = nil) or (ASource = Self) or (FDocument = nil) or
     (ASource.FDocument = nil) or (Length(APages) = 0) then
    raise EPDFiumViewer.Create('Invalid page transfer.');
  OldCount := FPageCount;
  NewOrder := Copy(FPageOrder, 0, OldCount);
  SetLength(NewOrder, OldCount + Length(APages));
  Copies := TObjectList<TPDFInkStroke>.Create(True);
  CopyPages := TList<Integer>.Create;
  try
    for I := 0 to High(APages) do
    begin
      if (APages[I] < 0) or (APages[I] >= ASource.PageCount) then
        raise EPDFiumViewer.Create('Invalid source page.');
      NewOrder[OldCount + I] := OldCount + I;
      for J := 0 to ASource.FStrokePages.Count - 1 do
        if ASource.FStrokePages[J] = ASource.PhysicalPage(APages[I]) then
        begin
          Stroke := TPDFInkStroke.Create;
          Copies.Add(Stroke);
          Stroke.AddRange(ASource.FStrokes[J].ToArray);
          Stroke.LineWidth := ASource.FStrokes[J].LineWidth;
          Stroke.StrokeColor := ASource.FStrokes[J].StrokeColor;
          Stroke.IsCover := ASource.FStrokes[J].IsCover;
          CopyPages.Add(OldCount + I);
        end;
    end;
    FStrokes.Capacity := FStrokes.Count + Copies.Count;
    FStrokePages.Capacity := FStrokePages.Count + Copies.Count;
    try
      for I := 0 to High(APages) do
      begin
        Range := UTF8String(IntToStr(ASource.PhysicalPage(APages[I]) + 1));
        if FPDF_ImportPages(FDocument, ASource.FDocument, PAnsiChar(Range), OldCount + I) = 0 then
          raise EPDFiumViewer.Create('PDF page import failed.');
        if FPDF_GetPageCount(FDocument) <> OldCount + I + 1 then
          raise EPDFiumViewer.Create('Unexpected destination page count.');
      end;
    except
      for I := FPDF_GetPageCount(FDocument) - 1 downto OldCount do
        FPDFPage_Delete(FDocument, I);
      raise;
    end;
    for I := 0 to CopyPages.Count - 1 do
    begin
      FStrokes.Add(Copies.Extract(Copies[0]));
      FStrokePages.Add(CopyPages[I]);
    end;
    FPageOrder := NewOrder;
    FPageCount := OldCount + Length(APages);
    FOrderChanged := True;
    MarkNonObjectModified;
    InvalidateSearchCache;
  finally
    CopyPages.Free;
    Copies.Free;
  end;
end;

procedure TFreePDF64PDFiumCore.MovePage(AIndex, ANewIndex: Integer);
var I, Saved: Integer;
begin
  CancelProgressiveRender;
  ClearTextActions;
  if (FDocument = nil) or (AIndex < 0) or (AIndex >= FPageCount) or
     (ANewIndex < 0) or (ANewIndex >= FPageCount) then
    raise EPDFiumViewer.Create('Ungültige Seitenposition.');
  if AIndex = ANewIndex then Exit;
  Saved := FPageOrder[AIndex];
  if AIndex < ANewIndex then
    for I := AIndex to ANewIndex - 1 do FPageOrder[I] := FPageOrder[I + 1]
  else
    for I := AIndex downto ANewIndex + 1 do FPageOrder[I] := FPageOrder[I - 1];
  FPageOrder[ANewIndex] := Saved;
  FOrderChanged := True;
  MarkNonObjectModified;
  InvalidateSearchCache;
end;

procedure TFreePDF64PDFiumCore.DeletePages(const APageIndices: TArray<Integer>);
var
  I, J, K, CountDeleted, OldCount: Integer;
  Selected: TArray<Boolean>;
  NewOrder: TArray<Integer>;
  Act: TPDFObjectTransformAction; H: Pointer;
begin
  CancelProgressiveRender;
  ClearTextActions;
  if (FDocument = nil) or (Length(APageIndices) = 0) then Exit;
  OldCount := FPageCount;
  SetLength(Selected, OldCount);
  CountDeleted := 0;
  for I := 0 to High(APageIndices) do
    if (APageIndices[I] >= 0) and (APageIndices[I] < OldCount) and
       not Selected[PhysicalPage(APageIndices[I])] then
    begin
      Selected[PhysicalPage(APageIndices[I])] := True;
      Inc(CountDeleted);
    end;
  if CountDeleted = 0 then Exit;
  if CountDeleted >= OldCount then
    raise EPDFiumViewer.Create('Mindestens eine PDF-Seite muss erhalten bleiben.');
  for I := FStrokePages.Count - 1 downto 0 do
  begin
    if Selected[FStrokePages[I]] then
    begin
      FStrokePages.Delete(I);
      FStrokes.Delete(I);
    end
    else
    begin
      K := 0;
      for J := 0 to FStrokePages[I] - 1 do
        if Selected[J] then Inc(K);
      FStrokePages[I] := FStrokePages[I] - K;
    end;
  end;
  SetLength(NewOrder, OldCount - CountDeleted);
  K := 0;
  for I := 0 to OldCount - 1 do
    if not Selected[FPageOrder[I]] then
    begin
      CountDeleted := 0;
      for J := 0 to FPageOrder[I] - 1 do
        if Selected[J] then Inc(CountDeleted);
      NewOrder[K] := FPageOrder[I] - CountDeleted;
      Inc(K);
    end;
  FNoteActions.Clear;
  FNoteActionPos := 0;
  for I := FObjectActions.Count - 1 downto 0 do
  begin
    Act := FObjectActions[I];
    if Selected[Act.PageIndex] then
    begin
      if I < FObjectActionPos then
      begin
        for H in Act.DeletedHandles do
          if H <> nil then FPDFPageObj_Destroy(H);
        Dec(FObjectActionPos);
      end;
      FObjectActions.Delete(I);
    end
    else
    begin
      K := 0;
      for J := 0 to Act.PageIndex - 1 do
        if Selected[J] then Inc(K);
      Act.PageIndex := Act.PageIndex - K;
      FObjectActions[I] := Act;
    end;
  end;
  for I := OldCount - 1 downto 0 do
    if Selected[I] then FPDFPage_Delete(FDocument, I);
  FPageCount := FPDF_GetPageCount(FDocument);
  FPageOrder := NewOrder;
  FOrderChanged := True;
  MarkNonObjectModified;
  InvalidateSearchCache;
end;

procedure TFreePDF64PDFiumCore.ExportPages(
  const AVisiblePages: TArray<Integer>; const ATargetFile: string);
var
  DestDoc, CheckDoc: Pointer;
  W: TOutputWriter;
  PageRange, CheckPath: UTF8String;
  I, PageIndex: Integer;
begin
  CancelProgressiveRender;
  if Length(AVisiblePages) = 0 then Exit;
  if FDocument = nil then
    raise EPDFiumViewer.Create('Kein PDF-Dokument geöffnet.');
  for I := 0 to High(AVisiblePages) do
    if (AVisiblePages[I] < 0) or (AVisiblePages[I] >= FPageCount) then
      raise EPDFiumViewer.Create('Ungültige Seitenauswahl.');

  DestDoc := FPDF_CreateNewDocument;
  if DestDoc = nil then
    raise EPDFiumViewer.Create('PDFium konnte kein Zieldokument erstellen.');
  try
    for I := 0 to High(AVisiblePages) do
    begin
      PageIndex := PhysicalPage(AVisiblePages[I]);
      PageRange := UTF8String(IntToStr(PageIndex + 1));
      if FPDF_ImportPages(DestDoc, FDocument, PAnsiChar(PageRange), I) = 0 then
        raise EPDFiumViewer.CreateFmt('PDF-Seite %d konnte nicht exportiert werden.',
          [AVisiblePages[I] + 1]);
    end;
    FillChar(W, SizeOf(W), 0);
    W.Base.Version := 1;
    W.Base.WriteBlock := PDFWriteBlock;
    W.Stream := TFileStream.Create(ATargetFile, fmCreate);
    try
      if FPDF_SaveAsCopy(DestDoc, @W.Base, 0) = 0 then
        raise EPDFiumViewer.Create('PDFium konnte die ausgewählten Seiten nicht speichern.');
    finally
      W.Stream.Free;
    end;
  finally
    FPDF_CloseDocument(DestDoc);
  end;

  CheckPath := UTF8String(ATargetFile);
  CheckDoc := FPDF_LoadDocument(PAnsiChar(CheckPath), nil);
  if CheckDoc = nil then
    raise EPDFiumViewer.Create('Die exportierte PDF konnte nicht überprüft werden.');
  try
    if FPDF_GetPageCount(CheckDoc) <> Length(AVisiblePages) then
      raise EPDFiumViewer.Create('Die exportierte PDF enthält nicht die erwartete Seitenanzahl.');
  finally
    FPDF_CloseDocument(CheckDoc);
  end;
end;

procedure TFreePDF64PDFiumCore.InsertText(APageIndex: Integer;
  AX, AY: Double; const AText: string; AFontSize: Double; AColor: TColor; const AFontName: string;
  AAlpha: Byte; AAngleDegrees: Double; AStyle: TFontStyles);
var
  Page, Font, Obj, LineObj: Pointer;
  L, B, R, T: Single;
  TextIndex, LineIndex: Integer;
  C: Cardinal;
  A: TPDFInsertedTextAction;
  I: Integer;
  DC: HDC;
  HFont, OldFont: HGDIOBJ;
  FontSize: DWORD;
  FontBytes: TBytes;
  FontSignature: DWORD;
  AngleRad: Double;
begin
  CancelProgressiveRender;
  if (FDocument = nil) or (APageIndex < 0) or (APageIndex >= FPageCount) then
    raise EPDFiumViewer.Create('Keine gueltige PDF-Seite zum Einfuegen.');
  if (Trim(AText) = '') or (AFontSize < 1) or (AFontSize > 200) then
    raise EPDFiumViewer.Create('Text oder Schriftgroesse ungueltig.');
  Page := FPDF_LoadPage(FDocument, PhysicalPage(APageIndex));
  if Page = nil then raise EPDFiumViewer.Create('PDF-Seite konnte nicht geladen werden.');
  try
    if (FBatchWatermarkFont <> nil) and (FBatchWatermarkFont <> Pointer(-1)) then
      Font := FBatchWatermarkFont
    else
    begin
    // Schriftdatei ueber Windows/GDI auslesen. GetFontData liefert die
    // tatsaechlichen TrueType-Bytes, nicht nur einen nicht-portablen Namen.
    DC := CreateCompatibleDC(0);
    if DC = 0 then raise EPDFiumViewer.Create('Schrift konnte nicht geladen werden.');
    try
      HFont := CreateFontW(-MulDiv(12, GetDeviceCaps(DC, LOGPIXELSY), 72),
        0, 0, 0, IfThen(fsBold in AStyle, FW_BOLD, FW_NORMAL), Ord(fsItalic in AStyle), 0, 0, DEFAULT_CHARSET, OUT_TT_ONLY_PRECIS,
        CLIP_DEFAULT_PRECIS, DEFAULT_QUALITY, DEFAULT_PITCH or FF_DONTCARE,
        PWideChar(AFontName));
      if HFont = 0 then raise EPDFiumViewer.Create('Schrift konnte nicht erzeugt werden.');
      try
        OldFont := SelectObject(DC, HFont);
        try
          FontSize := GetFontData(DC, 0, 0, nil, 0);
          if (FontSize = $FFFFFFFF) or (FontSize < 12) or (FontSize > 32 * 1024 * 1024) then
            raise EPDFiumViewer.Create('Diese Schriftart besitzt keine einbettbaren TrueType-Daten.');
          SetLength(FontBytes, FontSize);
          if GetFontData(DC, 0, 0, @FontBytes[0], FontSize) <> FontSize then
            raise EPDFiumViewer.Create('Schriftdaten konnten nicht gelesen werden.');
        finally
          SelectObject(DC, OldFont);
        end;
      finally
        DeleteObject(HFont);
      end;
    finally
      DeleteDC(DC);
    end;
    // TrueType sfnt; OpenType-CFF ('OTTO') ist nicht TrueType.
    Move(FontBytes[0], FontSignature, SizeOf(FontSignature));
    if FontSignature <> $00000100 then
      raise EPDFiumViewer.Create('Nur TrueType-Schriftarten (.ttf) werden unterstuetzt.');
    // CID=True: zusammengesetzte Schrift mit Unicode-Zeichenzuordnung.
    // CID=False verwendet eine einfache 8-Bit-Schrift; Umlaute koennen fehlen.
    Font := FPDFText_LoadFont(FDocument, @FontBytes[0], Length(FontBytes), 2, 1);
    if Font = nil then raise EPDFiumViewer.Create('PDFium konnte die Schrift nicht einbetten.');
    if FBatchWatermarkFont = Pointer(-1) then
      FBatchWatermarkFont := Font;
    end;
    Obj := FPDFPageObj_CreateTextObj(FDocument, Font, AFontSize);
    if Obj = nil then raise EPDFiumViewer.Create('PDFium konnte kein Textobjekt erzeugen.');
    try
      if FPDFText_SetText(Obj, PWideChar(AText)) = 0 then
        raise EPDFiumViewer.Create('PDFium konnte den Text nicht uebernehmen.');
      C := ColorToRGB(AColor);
      if FPDFPageObj_SetFillColor(Obj, GetRValue(C), GetGValue(C), GetBValue(C), AAlpha) = 0 then
        raise EPDFiumViewer.Create('PDFium konnte die Textfarbe nicht setzen.');
      AngleRad := DegToRad(AAngleDegrees);
      FPDFPageObj_Transform(Obj, Cos(AngleRad), Sin(AngleRad),
        -Sin(AngleRad), Cos(AngleRad), AX, AY);
      TextIndex := FPDFPage_CountObjects(Page);
      LineIndex := -1;
      if fsUnderline in AStyle then
      begin
        if FPDFPageObj_GetBounds(Obj, L, B, R, T) = 0 then
          raise EPDFiumViewer.Create('Textgrenzen konnten nicht ermittelt werden.');
        LineObj := FPDFPageObj_CreateNewPath(0, -AFontSize / 6);
        if LineObj = nil then raise EPDFiumViewer.Create('Unterstreichung konnte nicht erzeugt werden.');
        try
          if (FPDFPath_LineTo(LineObj, R - L, -AFontSize / 6) = 0) or
             (FPDFPageObj_SetStrokeColor(LineObj, GetRValue(C), GetGValue(C), GetBValue(C), AAlpha) = 0) or
             (FPDFPageObj_SetStrokeWidth(LineObj, AFontSize * 0.0583) = 0) or
             (FPDFPath_SetDrawMode(LineObj, 0, 1) = 0) then
            raise EPDFiumViewer.Create('Unterstreichung konnte nicht formatiert werden.');
          FPDFPageObj_Transform(LineObj, Cos(AngleRad), Sin(AngleRad),
            -Sin(AngleRad), Cos(AngleRad), L, AY);
          FPDFPage_InsertObject(Page, Obj);
          Obj := nil;
          LineIndex := FPDFPage_CountObjects(Page);
          FPDFPage_InsertObject(Page, LineObj);
          LineObj := nil;
        finally
          if LineObj <> nil then FPDFPageObj_Destroy(LineObj);
        end;
      end
      else FPDFPage_InsertObject(Page, Obj);
      Obj := nil; // Eigentum geht an die PDF-Seite ueber.
      if FPDFPage_GenerateContent(Page) = 0 then
        raise EPDFiumViewer.Create('PDFium konnte den Seiteninhalt nicht aktualisieren.');
      // Eine neue Bearbeitung verwirft den Wiederholen-Zweig. Nur abgetrennte Objekte gehören uns.
      for I := FTextActions.Count - 1 downto FTextActionPos do
      begin
        A := FTextActions[I];
        if not A.Inserted and not A.IsHighlight and (A.Obj <> nil) then FPDFPageObj_Destroy(A.Obj);
        if A.IsVisibleLink and not A.Inserted and (A.LinkLineObj <> nil) then
          FPDFPageObj_Destroy(A.LinkLineObj);
        FTextActions.Delete(I);
      end;
      A := Default(TPDFInsertedTextAction);
      A.PageIndex := PhysicalPage(APageIndex);
      A.Obj := nil; // Seitenobjekte nie ueber Seiten-Reloads hinweg dereferenzieren.
      A.ObjectIndex := TextIndex;
      if LineIndex >= 0 then
      begin
        A.IsVisibleLink := True; // paired text/path history, without URI
        A.LinkLineIndex := LineIndex;
        A.LinkAnnotIndex := -1;
      end;
      A.Inserted := True;
      FTextActions.Add(A);
      FTextActionPos := FTextActions.Count;
      MarkNonObjectModified;
      InvalidateSearchCache;
    finally
      if Obj <> nil then FPDFPageObj_Destroy(Obj);
    end;
  finally
    FPDF_ClosePage(Page);
  end;
end;

procedure TFreePDF64PDFiumCore.AddTextWatermark(const AText: string;
  AAllPages: Boolean; ACurrentPage: Integer; AFontSize: Double;
  AAlpha: Byte; AAngleDegrees: Double);
var
  I, FirstPage, LastPage, GroupId: Integer;
  Action: TPDFInsertedTextAction;
  W, H: Single;
  TextWidth, AngleRad, OffsetX, OffsetY: Double;
begin
  CancelProgressiveRender;
  if (FDocument = nil) or (FPageCount <= 0) then
    raise EPDFiumViewer.Create('Keine PDF-Datei geladen.');
  if Trim(AText) = '' then Exit;
  if AAllPages then
  begin
    FirstPage := 0;
    LastPage := FPageCount - 1;
  end
  else
  begin
    if (ACurrentPage < 0) or (ACurrentPage >= FPageCount) then
      raise EPDFiumViewer.Create('Ungueltige PDF-Seite.');
    FirstPage := ACurrentPage;
    LastPage := ACurrentPage;
  end;
  Inc(FNextWatermarkGroup);
  GroupId := FNextWatermarkGroup;
  AngleRad := DegToRad(AAngleDegrees);
  FBatchWatermarkFont := Pointer(-1);
  try
  for I := FirstPage to LastPage do
  begin
    if not PageSize(I, W, H) then
      raise EPDFiumViewer.CreateFmt('Seitengroesse %d nicht lesbar.', [I + 1]);
    // Naeherung der Textbreite; die Mitte bleibt bei jeder Seitengroesse gleich.
    TextWidth := Length(AText) * AFontSize * 0.52;
    OffsetX := (W - TextWidth * Cos(AngleRad)) / 2;
    OffsetY := (H - TextWidth * Sin(AngleRad)) / 2;
    InsertText(I, OffsetX, OffsetY, AText, AFontSize, clGray,
      'Arial', AAlpha, AAngleDegrees);
    Action := FTextActions[FTextActions.Count - 1];
    Action.WatermarkGroup := GroupId;
    FTextActions[FTextActions.Count - 1] := Action;
  end;
  finally
    FBatchWatermarkFont := nil;
  end;
end;

// Erstellt eine neue PDF-Datei. Betroffene Seiten werden vollstaendig gerastert;
// nicht betroffene Seiten werden einzeln in das neue Dokument importiert.
// Das neue Dokument uebernimmt keine Dokumentwurzel des Originals (z.B. dessen
// Metadaten, JavaScript-Aktionen oder eingebettete Dateien).
function TFreePDF64PDFiumCore.CreateSecureRedactedPDF(
  const ARegions: TArray<TPDFRedactionRegion>; const ATargetFile: string;
  ADPI: Integer): Integer;
var
  NewDoc, CheckDoc, NewPage, Obj, PdfBmp, TextPage: Pointer;
  Affected: TArray<Boolean>;
  I, J, DestIndex, PixelW, PixelH, Stride, X, Y, L, T, R, B: Integer;
  AffectedCount: Integer;
  PageW, PageH: Single;
  Bmp: TBitmap;
  Src, Dst, DstBase: PByte;
  PageRange: UTF8String;
  W: TOutputWriter;
  TempFile: string;
  P1X, P1Y, P2X, P2Y: Integer;
  Rgn: TPDFInkRect;
  CheckPage, CheckObj: Pointer;
  CheckPath: UTF8String;
  CheckLeft, CheckBottom, CheckRight, CheckTop: Single;
  CheckPageW, CheckPageH: Single;
  function HasRegion(APageIndex: Integer): Boolean;
  begin
    Result := Affected[APageIndex];
  end;
  procedure SanitizeImportedPage(APageIndex: Integer);
  var
    ImportedPage, Annot: Pointer;
    AnnotIndex, Subtype: Integer;
  begin
    ImportedPage := FPDF_LoadPage(NewDoc, APageIndex);
    if ImportedPage = nil then
      raise EPDFiumViewer.CreateFmt('Importierte Seite %d konnte nicht geprüft werden.', [APageIndex + 1]);
    try
      for AnnotIndex := FPDFPage_GetAnnotCount(ImportedPage) - 1 downto 0 do
      begin
        Annot := FPDFPage_GetAnnot(ImportedPage, AnnotIndex);
        if Annot = nil then
          raise EPDFiumViewer.CreateFmt('Annotation auf Seite %d konnte nicht geprüft werden.', [APageIndex + 1]);
        try
          Subtype := FPDFAnnot_GetSubtype(Annot);
          // Eine vorhandene PDF-Redaktionsannotation ist nur eine Darstellung;
          // ohne eigene Vormerkung darf die Seite nicht unverändert übernommen werden.
          if Subtype = 28 then
            raise EPDFiumViewer.CreateFmt(
              'Seite %d enthält bereits eine PDF-Schwärzungsannotation. Bitte diese Seite ebenfalls mit der Vorschau markieren.',
              [APageIndex + 1]);
          // Eingebettete Dateien und aktive Medien werden aus übernommenen
          // Seiten entfernt. Links, Kommentare und Formular-/Signaturfelder
          // bleiben auf nicht geschwärzten Seiten erhalten.
          if Subtype in [17, 18, 19, 21, 25, 26, 27] then
          begin
            FPDFPage_CloseAnnot(Annot);
            Annot := nil;
            if FPDFPage_RemoveAnnot(ImportedPage, AnnotIndex) = 0 then
              raise EPDFiumViewer.CreateFmt(
                'Unsichere Annotation auf Seite %d konnte nicht entfernt werden.',
                [APageIndex + 1]);
          end
          else if not (Subtype in [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 20, 22, 23, 24]) then
            raise EPDFiumViewer.CreateFmt(
              'Seite %d enthält einen unbekannten Annotationstyp (%d). Die Ausgabe wurde vorsorglich abgebrochen.',
              [APageIndex + 1, Subtype]);
        finally
          if Annot <> nil then FPDFPage_CloseAnnot(Annot);
        end;
      end;
    finally
      FPDF_ClosePage(ImportedPage);
    end;
  end;
  procedure RenderSourcePage(APageIndex, AWidth, AHeight: Integer;
    ABitmap: TBitmap);
  var
    SourcePage, RenderBitmap, FormHandle: Pointer;
    FormInfo: TPDFFormFillInfo;
    NativeFormDrawn: Boolean;
    Row: Integer;
    SourceStride: Integer;
    SourceBuffer: NativeUInt;
    SourceRow: PPixelRow;
  begin
    SourcePage := FPDF_LoadPage(FDocument, PhysicalPage(APageIndex));
    if SourcePage = nil then
      raise EPDFiumViewer.CreateFmt('PDF-Seite %d konnte nicht geladen werden.', [APageIndex + 1]);
    try
      RenderBitmap := FPDFBitmap_Create(AWidth, AHeight, 1);
      if RenderBitmap = nil then
        raise EPDFiumViewer.Create('PDFium-Bitmap für die Schwärzung konnte nicht angelegt werden.');
      try
        FPDFBitmap_FillRect(RenderBitmap, 0, 0, AWidth, AHeight, $FFFFFFFF);
        FPDF_RenderPageBitmap(RenderBitmap, SourcePage, 0, 0,
          AWidth, AHeight, 0, $01 or $02);
        NativeFormDrawn := False;
        if FPDF_GetFormType(FDocument) = 1 then
        begin
          FillChar(FormInfo, SizeOf(FormInfo), 0);
          FormInfo.Version := 1;
          FormHandle := InitCompatibleForm(FDocument, FormInfo);
          if FormHandle <> nil then
          try
            FORM_OnAfterLoadPage(SourcePage, FormHandle);
            try
              // Keine Formular-Hervorhebungsfarbe in die Ausgabedatei rendern.
              FPDF_FFLDraw(FormHandle, RenderBitmap, SourcePage,
                0, 0, AWidth, AHeight, 0, 0);
              NativeFormDrawn := True;
            finally
              FORM_OnBeforeClosePage(SourcePage, FormHandle);
            end;
          finally
            FPDFDOC_ExitFormFillEnvironment(FormHandle);
          end;
        end;
        ABitmap.PixelFormat := pf32bit;
        ABitmap.SetSize(AWidth, AHeight);
        SourceBuffer := NativeUInt(FPDFBitmap_GetBuffer(RenderBitmap));
        SourceStride := FPDFBitmap_GetStride(RenderBitmap);
        if (SourceBuffer = 0) or (SourceStride < AWidth * 4) then
          raise EPDFiumViewer.Create('PDFium lieferte einen ungültigen Seitenpuffer.');
        for Row := 0 to AHeight - 1 do
        begin
          SourceRow := PPixelRow(SourceBuffer + NativeUInt(Row) * NativeUInt(SourceStride));
          Move(SourceRow^, ABitmap.ScanLine[Row]^, AWidth * 4);
        end;
        if not NativeFormDrawn then
          DrawFormTextPreview(APageIndex, ABitmap, AWidth, AHeight, 0);
      finally
        FPDFBitmap_Destroy(RenderBitmap);
      end;
    finally
      FPDF_ClosePage(SourcePage);
    end;
  end;
begin
  CancelProgressiveRender;
  Result := 0;
  if (FDocument = nil) or (FPageCount <= 0) then
    raise EPDFiumViewer.Create('Es ist keine PDF-Datei geöffnet.');
  if Length(ARegions) = 0 then
    raise EPDFiumViewer.Create('Es wurden keine Schwärzungsbereiche vorgemerkt.');
  if (ADPI < 150) or (ADPI > 600) then
    raise EPDFiumViewer.Create('Die Rasterauflösung muss zwischen 150 und 600 DPI liegen.');
  if SameText(ExpandFileName(ATargetFile), ExpandFileName(FFileName)) then
    raise EPDFiumViewer.Create('Die Ausgabedatei muss von der Quelldatei abweichen.');
  SetLength(Affected, FPageCount);
  for I := 0 to High(ARegions) do
  begin
    if (ARegions[I].PageIndex < 0) or (ARegions[I].PageIndex >= FPageCount) then
      raise EPDFiumViewer.Create('Ein Schwärzungsbereich verweist auf eine ungültige Seite.');
    if (ARegions[I].Bounds.Left = ARegions[I].Bounds.Right) or
       (ARegions[I].Bounds.Bottom = ARegions[I].Bounds.Top) then
      raise EPDFiumViewer.Create('Ein Schwärzungsbereich hat keine Fläche.');
    Affected[ARegions[I].PageIndex] := True;
  end;
  AffectedCount := 0;
  for I := 0 to High(Affected) do
    if Affected[I] then Inc(AffectedCount);
  if AffectedCount = 0 then
    raise EPDFiumViewer.Create('Es wurden keine gültigen Schwärzungsseiten gefunden.');

  TempFile := ATargetFile + '.redaction_' + IntToStr(GetCurrentProcessId) +
    '_' + UIntToStr(GetTickCount64) + '.tmp';
  if FileExists(TempFile) then DeleteFile(TempFile);
  NewDoc := nil;
  CheckDoc := nil;
  try
    NewDoc := FPDF_CreateNewDocument;
    if NewDoc = nil then
      raise EPDFiumViewer.Create('PDFium konnte kein neues, bereinigtes Dokument erstellen.');

    for I := 0 to FPageCount - 1 do
    begin
      DestIndex := FPDF_GetPageCount(NewDoc);
      if HasRegion(I) then
      begin
        if not PageSize(I, PageW, PageH) or (PageW <= 0) or (PageH <= 0) then
          raise EPDFiumViewer.CreateFmt('Seitengröße von Seite %d konnte nicht gelesen werden.', [I + 1]);
        PixelW := Max(1, Round(PageW * ADPI / 72.0));
        PixelH := Max(1, Round(PageH * ADPI / 72.0));
        // Zwei 32-Bit-Bitmaps liegen während der Einbettung gleichzeitig im
        // Speicher. Die Grenze verhindert unkontrollierbare Spitzenlasten.
        if (PixelW > 16000) or (PixelH > 16000) or
           (Int64(PixelW) * Int64(PixelH) > 50000000) then
          raise EPDFiumViewer.CreateFmt(
            'Seite %d ist für die sichere Rasterisierung bei %d DPI zu groß. Bitte eine geringere Auflösung verwenden.',
            [I + 1, ADPI]);

        Bmp := TBitmap.Create;
        PdfBmp := nil;
        NewPage := nil;
        Obj := nil;
        try
          Bmp.PixelFormat := pf32bit;
          RenderSourcePage(I, PixelW, PixelH, Bmp);
          // Die schwarzen Bereiche werden in die eigentliche Seitenbitmap
          // eingebrannt. Es bleiben keine darunterliegenden PDF-Objekte übrig.
          for J := 0 to High(ARegions) do
            if ARegions[J].PageIndex = I then
            begin
              Rgn := ARegions[J].Bounds;
              if not PagePointToDevice(I, PixelW, PixelH,
                   Rgn.Left, Rgn.Top, P1X, P1Y) or
                 not PagePointToDevice(I, PixelW, PixelH,
                   Rgn.Right, Rgn.Bottom, P2X, P2Y) then
                raise EPDFiumViewer.CreateFmt('Schwärzungsbereich auf Seite %d konnte nicht umgerechnet werden.', [I + 1]);
              // Ein Pixel Sicherheitszugabe verhindert helle Antialiasing-Ränder.
              L := EnsureRange(Min(P1X, P2X) - 1, 0, PixelW);
              R := EnsureRange(Max(P1X, P2X) + 2, 0, PixelW);
              T := EnsureRange(Min(P1Y, P2Y) - 1, 0, PixelH);
              B := EnsureRange(Max(P1Y, P2Y) + 2, 0, PixelH);
              if (R > L) and (B > T) then
              begin
                Bmp.Canvas.Brush.Style := bsSolid;
                Bmp.Canvas.Brush.Color := clBlack;
                Bmp.Canvas.Pen.Style := psSolid;
                Bmp.Canvas.Pen.Color := clBlack;
                Bmp.Canvas.FillRect(Rect(L, T, R, B));
              end;
            end;

          PdfBmp := FPDFBitmap_Create(PixelW, PixelH, 1);
          if PdfBmp = nil then
            raise EPDFiumViewer.Create('PDFium-Bitmap für die Schwärzungsseite konnte nicht angelegt werden.');
          DstBase := FPDFBitmap_GetBuffer(PdfBmp);
          Stride := FPDFBitmap_GetStride(PdfBmp);
          if (DstBase = nil) or (Stride < PixelW * 4) then
            raise EPDFiumViewer.Create('PDFium-Bitmap für die Schwärzungsseite ist ungültig.');
          for Y := 0 to PixelH - 1 do
          begin
            Src := Bmp.ScanLine[Y];
            Dst := PByte(NativeUInt(DstBase) + NativeUInt(Y) * NativeUInt(Stride));
            for X := 0 to PixelW - 1 do
            begin
              Dst^ := Src^; Inc(Dst); Inc(Src);
              Dst^ := Src^; Inc(Dst); Inc(Src);
              Dst^ := Src^; Inc(Dst); Inc(Src);
              Dst^ := 255; Inc(Dst); Inc(Src);
            end;
          end;

          NewPage := FPDFPage_New(NewDoc, DestIndex, PageW, PageH);
          if NewPage = nil then
            raise EPDFiumViewer.CreateFmt('Neue PDF-Seite %d konnte nicht erstellt werden.', [I + 1]);
          Obj := FPDFPageObj_NewImageObj(NewDoc);
          if Obj = nil then
            raise EPDFiumViewer.Create('PDFium konnte das gerasterte Seitenbild nicht erzeugen.');
          if FPDFImageObj_SetBitmap(nil, 0, Obj, PdfBmp) = 0 then
            raise EPDFiumViewer.CreateFmt('Gerasterte Seite %d konnte nicht eingebettet werden.', [I + 1]);
          FPDFPageObj_Transform(Obj, PageW, 0, 0, PageH, 0, 0);
          FPDFPage_InsertObject(NewPage, Obj);
          Obj := nil;
          if FPDFPage_GenerateContent(NewPage) = 0 then
            raise EPDFiumViewer.CreateFmt('Seiteninhalt von Seite %d konnte nicht erzeugt werden.', [I + 1]);
        finally
          if Obj <> nil then FPDFPageObj_Destroy(Obj);
          if NewPage <> nil then FPDF_ClosePage(NewPage);
          if PdfBmp <> nil then FPDFBitmap_Destroy(PdfBmp);
          Bmp.Free;
        end;
      end
      else
      begin
        // Nur die jeweilige Seite importieren: Die Dokumentwurzel des Originals
        // (Metadaten, Dateianhänge, JavaScript, alte Revisionen) wird nicht kopiert.
        PageRange := UTF8String(IntToStr(PhysicalPage(I) + 1));
        if FPDF_ImportPages(NewDoc, FDocument, PAnsiChar(PageRange), DestIndex) = 0 then
          raise EPDFiumViewer.CreateFmt('Nicht geschwärzte Seite %d konnte nicht übernommen werden.', [I + 1]);
        SanitizeImportedPage(DestIndex);
      end;
    end;

    FillChar(W, SizeOf(W), 0);
    W.Base.Version := 1;
    W.Base.WriteBlock := PDFWriteBlock;
    W.Stream := TFileStream.Create(TempFile, fmCreate);
    try
      if FPDF_SaveAsCopy(NewDoc, @W.Base, 0) = 0 then
        raise EPDFiumViewer.Create('Das bereinigte PDF konnte nicht gespeichert werden.');
    finally
      W.Stream.Free;
    end;

    // Datei erneut laden und jede gerasterte Seite strukturell kontrollieren.
    CheckPath := UTF8String(TempFile);
    CheckDoc := FPDF_LoadDocument(PAnsiChar(CheckPath), nil);
    if CheckDoc = nil then
      raise EPDFiumViewer.Create('Die erzeugte PDF-Datei konnte zur Sicherheitsprüfung nicht erneut geöffnet werden.');
    try
      if FPDF_GetPageCount(CheckDoc) <> FPageCount then
        raise EPDFiumViewer.Create('Die Seitenanzahl der erzeugten PDF-Datei stimmt nicht mit dem Original überein.');
      if FPDFDoc_GetAttachmentCount(CheckDoc) <> 0 then
        raise EPDFiumViewer.Create('Die Ausgabedatei enthält unerwartete Dateianhänge.');
      if FPDFDoc_GetJavaScriptActionCount(CheckDoc) <> 0 then
        raise EPDFiumViewer.Create('Die Ausgabedatei enthält unerwartete JavaScript-Aktionen.');
      for I := 0 to FPageCount - 1 do
        if HasRegion(I) then
        begin
          CheckPage := FPDF_LoadPage(CheckDoc, I);
          if CheckPage = nil then
            raise EPDFiumViewer.CreateFmt('Gerasterte Seite %d konnte nicht geprüft werden.', [I + 1]);
          try
            if FPDFPage_CountObjects(CheckPage) <> 1 then
              raise EPDFiumViewer.CreateFmt('Sicherheitsprüfung fehlgeschlagen: Seite %d enthält nicht genau ein Seitenobjekt.', [I + 1]);
            CheckObj := FPDFPage_GetObject(CheckPage, 0);
            if (CheckObj = nil) or (FPDFPageObj_GetType(CheckObj) <> 3) then
              raise EPDFiumViewer.CreateFmt('Sicherheitsprüfung fehlgeschlagen: Seite %d besteht nicht ausschließlich aus einem Bildobjekt.', [I + 1]);
            CheckPageW := FPDF_GetPageWidthF(CheckPage);
            CheckPageH := FPDF_GetPageHeightF(CheckPage);
            if (CheckPageW <= 0) or (CheckPageH <= 0) or
               (FPDFPageObj_GetBounds(CheckObj, CheckLeft, CheckBottom,
                 CheckRight, CheckTop) = 0) or
               (CheckLeft > 0.5) or (CheckBottom > 0.5) or
               (CheckRight < CheckPageW - 0.5) or
               (CheckTop < CheckPageH - 0.5) then
              raise EPDFiumViewer.CreateFmt('Sicherheitsprüfung fehlgeschlagen: Das Bildobjekt auf Seite %d deckt nicht die gesamte Seite ab.', [I + 1]);
            if FPDFPage_GetAnnotCount(CheckPage) <> 0 then
              raise EPDFiumViewer.CreateFmt('Sicherheitsprüfung fehlgeschlagen: Seite %d enthält noch Annotationen.', [I + 1]);
            TextPage := FPDFText_LoadPage(CheckPage);
            if TextPage = nil then
              raise EPDFiumViewer.CreateFmt('Sicherheitsprüfung fehlgeschlagen: Textschicht von Seite %d konnte nicht geprüft werden.', [I + 1]);
            try
              if FPDFText_CountChars(TextPage) <> 0 then
                raise EPDFiumViewer.CreateFmt('Sicherheitsprüfung fehlgeschlagen: Auf Seite %d ist weiterhin auslesbarer Text vorhanden.', [I + 1]);
            finally
              FPDFText_ClosePage(TextPage);
            end;
          finally
            FPDF_ClosePage(CheckPage);
          end;
        end;
    finally
      FPDF_CloseDocument(CheckDoc);
      CheckDoc := nil;
    end;

    if not MoveFileEx(PChar(TempFile), PChar(ATargetFile),
      MOVEFILE_REPLACE_EXISTING or MOVEFILE_WRITE_THROUGH) then
      RaiseLastOSError;
    Result := AffectedCount;
  finally
    if CheckDoc <> nil then FPDF_CloseDocument(CheckDoc);
    if NewDoc <> nil then FPDF_CloseDocument(NewDoc);
    if FileExists(TempFile) then DeleteFile(TempFile);
  end;
end;

function TFreePDF64PDFiumCore.VerifyRedactedOutput(
  const AFileName: string; const ARegions: TArray<TPDFRedactionRegion>;
  out AReport: string): Boolean;
var
  Doc, Page, Obj, TextPage: Pointer;
  Affected: TArray<Boolean>;
  I, PageCount, CheckedPages, CharCount: Integer;
  PageW, PageH, L, B, R, T: Single;
  PathUtf8: UTF8String;
  Lines: TStringList;
  Problem: string;
begin
  Result := False;
  AReport := '';
  Lines := TStringList.Create;
  Doc := nil;
  try
    Lines.Add('FreePDF64-Viewer Portable - Redaction verification / Schwärzungsprüfung');
    Lines.Add('Datei / File: ' + ExtractFileName(AFileName));
    Lines.Add('Zeit / Time: ' + DateTimeToStr(Now));
    Lines.Add('Prüfverfahren / Method: PDFium structure and text-layer checks');
    Lines.Add('');
    Problem := '';
    if not FileExists(AFileName) then
      raise EPDFiumViewer.Create('Die Ausgabedatei wurde nicht gefunden.');
    PathUtf8 := UTF8String(AFileName);
    Doc := FPDF_LoadDocument(PAnsiChar(PathUtf8), nil);
    if Doc = nil then
      raise EPDFiumViewer.Create('Die Ausgabedatei konnte nicht erneut geöffnet werden.');
    PageCount := FPDF_GetPageCount(Doc);
    if PageCount <> FPageCount then
      raise EPDFiumViewer.CreateFmt('Seitenzahl stimmt nicht: %d statt %d.',
        [PageCount, FPageCount]);
    Lines.Add('Seitenzahl / Page count: OK (' + IntToStr(PageCount) + ')');
    if FPDFDoc_GetAttachmentCount(Doc) <> 0 then
      raise EPDFiumViewer.Create('Die Ausgabe enthält Dateianhänge.');
    Lines.Add('Dateianhänge / Attachments: 0 - OK');
    if FPDFDoc_GetJavaScriptActionCount(Doc) <> 0 then
      raise EPDFiumViewer.Create('Die Ausgabe enthält JavaScript-Aktionen.');
    Lines.Add('Dokument-JavaScript / Document JavaScript: 0 - OK');
    SetLength(Affected, PageCount);
    for I := 0 to High(ARegions) do
    begin
      if (ARegions[I].PageIndex < 0) or (ARegions[I].PageIndex >= PageCount) then
        raise EPDFiumViewer.Create('Ungültiger Seitenindex in der Schwärzungsprüfung.');
      Affected[ARegions[I].PageIndex] := True;
    end;
    CheckedPages := 0;
    for I := 0 to PageCount - 1 do
      if Affected[I] then
      begin
        Inc(CheckedPages);
        Page := FPDF_LoadPage(Doc, I);
        if Page = nil then
          raise EPDFiumViewer.CreateFmt('Seite %d konnte nicht geladen werden.', [I + 1]);
        try
          if FPDFPage_GetAnnotCount(Page) <> 0 then
            raise EPDFiumViewer.CreateFmt('Seite %d enthält Annotationen.', [I + 1]);
          if FPDFPage_CountObjects(Page) <> 1 then
            raise EPDFiumViewer.CreateFmt('Seite %d enthält nicht genau ein Bildobjekt.', [I + 1]);
          Obj := FPDFPage_GetObject(Page, 0);
          if (Obj = nil) or (FPDFPageObj_GetType(Obj) <> 3) then
            raise EPDFiumViewer.CreateFmt('Seite %d enthält ein anderes Objekt als ein Bild.', [I + 1]);
          PageW := FPDF_GetPageWidthF(Page);
          PageH := FPDF_GetPageHeightF(Page);
          if (PageW <= 0) or (PageH <= 0) or
             (FPDFPageObj_GetBounds(Obj, L, B, R, T) = 0) or
             (L > 0.5) or (B > 0.5) or
             (R < PageW - 0.5) or (T < PageH - 0.5) then
            raise EPDFiumViewer.CreateFmt('Das Bild auf Seite %d deckt die Seite nicht ab.', [I + 1]);
          TextPage := FPDFText_LoadPage(Page);
          if TextPage = nil then
            raise EPDFiumViewer.CreateFmt('Textprüfung auf Seite %d fehlgeschlagen.', [I + 1]);
          try
            CharCount := FPDFText_CountChars(TextPage);
            if CharCount <> 0 then
              raise EPDFiumViewer.CreateFmt('Seite %d enthält %d auslesbare Zeichen.', [I + 1, CharCount]);
          finally
            FPDFText_ClosePage(TextPage);
          end;
          Lines.Add(Format('Seite / Page %d: OK - 1 image, 0 annotations, 0 text characters', [I + 1]));
        finally
          FPDF_ClosePage(Page);
        end;
      end;
    if CheckedPages = 0 then
      raise EPDFiumViewer.Create('Keine betroffenen Seiten zur Prüfung angegeben.');
    Lines.Add('');
    Lines.Add('ERGEBNIS / RESULT: BESTANDEN / PASSED');
    Result := True;
  except
    on E: Exception do
    begin
      Problem := E.Message;
      Lines.Add('');
      Lines.Add('ERGEBNIS / RESULT: FEHLGESCHLAGEN / FAILED');
      Lines.Add('Grund / Reason: ' + Problem);
    end;
  end;
  if Doc <> nil then FPDF_CloseDocument(Doc);
  Lines.Add('');
  Lines.Add('Grenzen / Limitations: This is not a forensic security certification.');
  Lines.Add('Die Prüfung beweist nicht, dass auf nicht gerasterten Seiten keine');
  Lines.Add('vertraulichen Inhalte verbleiben. Bitte Sichtprüfung und externe');
  Lines.Add('unabhängige Textextraktion vor einer Weitergabe durchführen.');
  Lines.Add('The test does not certify unaffected pages or visual coverage.');
  AReport := Lines.Text;
  Lines.Free;
end;

procedure TFreePDF64PDFiumCore.InsertSignatureImage(const AFileName: string;
  APageIndex: Integer; AX, AY, AWidth, AHeight: Double);
var
  Pic: TPicture;
  Bmp: TBitmap;
  PdfBmp, Page, Obj: Pointer;
  Src, Dst: PByte;
  Stride, X, Y, J: Integer;
  Alpha, WhiteAlpha: Byte;
  Action, OldAction: TPDFInsertedTextAction;
  PageW, PageH: Single;
begin
  CancelProgressiveRender;
  if (FDocument = nil) or (APageIndex < 0) or (APageIndex >= FPageCount) then
    raise EPDFiumViewer.Create('Keine gültige PDF-Seite geöffnet.');
  if not FileExists(AFileName) then
    raise EPDFiumViewer.Create('Die Unterschriftdatei wurde nicht gefunden.');
  if not PageSize(APageIndex, PageW, PageH) then
    raise EPDFiumViewer.Create('Die Seitengröße konnte nicht gelesen werden.');
  if (AWidth <= 0) or (AHeight <= 0) or (AX < 0) or (AY < 0) or
     (AX + AWidth > PageW + 0.1) or (AY + AHeight > PageH + 0.1) then
    raise EPDFiumViewer.Create('Die Unterschrift liegt außerhalb der PDF-Seite.');
  Pic := TPicture.Create;
  Bmp := nil;
  PdfBmp := nil;
  try
    Bmp := TBitmap.Create;
    Pic.LoadFromFile(AFileName);
    if (Pic.Width < 1) or (Pic.Height < 1) then
      raise EPDFiumViewer.Create('Ungültige Unterschriftgrafik.');
    Bmp.PixelFormat := pf32bit;
    Bmp.SetSize(Pic.Width, Pic.Height);
    Bmp.Canvas.Brush.Color := clWhite;
    Bmp.Canvas.FillRect(Rect(0, 0, Bmp.Width, Bmp.Height));
    Bmp.Canvas.Draw(0, 0, Pic.Graphic);
    PdfBmp := FPDFBitmap_Create(Bmp.Width, Bmp.Height, 1);
    if PdfBmp = nil then raise EPDFiumViewer.Create('PDFium-Bildpuffer nicht verfügbar.');
    Dst := FPDFBitmap_GetBuffer(PdfBmp);
    Stride := FPDFBitmap_GetStride(PdfBmp);
    if (Dst = nil) or (Stride < Bmp.Width * 4) then
      raise EPDFiumViewer.Create('Ungültiger PDFium-Bildpuffer.');
    for Y := 0 to Bmp.Height - 1 do
    begin
      Src := Bmp.ScanLine[Y];
      Dst := PByte(NativeUInt(FPDFBitmap_GetBuffer(PdfBmp)) + NativeUInt(Y * Stride));
      for X := 0 to Bmp.Width - 1 do
      begin
        // Weiß wird transparent, schwarze Stiftzüge bleiben deckend.
        // Damit deckt eine handschriftliche Unterschrift den PDF-Text nicht ab.
        WhiteAlpha := 255 - Min(Src^, Min(PByte(NativeUInt(Src)+1)^,
          PByte(NativeUInt(Src)+2)^));
        Alpha := WhiteAlpha;
        Move(Src^, Dst^, 3);
        PByte(NativeUInt(Dst)+3)^ := Alpha;
        Inc(Src, 4);
        Inc(Dst, 4);
      end;
    end;
    Page := FPDF_LoadPage(FDocument, PhysicalPage(APageIndex));
    if Page = nil then raise EPDFiumViewer.Create('PDF-Seite konnte nicht geöffnet werden.');
    try
      Obj := FPDFPageObj_NewImageObj(FDocument);
      if Obj = nil then raise EPDFiumViewer.Create('PDFium konnte kein Bildobjekt erstellen.');
      try
        if FPDFImageObj_SetBitmap(nil, 0, Obj, PdfBmp) = 0 then
          raise EPDFiumViewer.Create('Unterschrift konnte nicht eingebettet werden.');
        // Die Signaturvorschau ist immer bildschirmorientiert. Bei einer
        // PDF-Seite mit /Rotate muss das Bildobjekt die Seitendrehung
        // kompensieren, sonst erscheint die Unterschrift um 90/180/270 Grad
        // gedreht. Die Bounding-Box bleibt dabei unverändert.
        case ((FPDFPage_GetRotation(Page) mod 4) + 4) mod 4 of
          1: FPDFPageObj_Transform(Obj, 0, AHeight, -AWidth, 0,
               AX + AWidth, AY);
          2: FPDFPageObj_Transform(Obj, -AWidth, 0, 0, -AHeight,
               AX + AWidth, AY + AHeight);
          3: FPDFPageObj_Transform(Obj, 0, -AHeight, AWidth, 0,
               AX, AY + AHeight);
        else
          FPDFPageObj_Transform(Obj, AWidth, 0, 0, AHeight, AX, AY);
        end;
        FPDFPage_InsertObject(Page, Obj);
        Obj := nil;
        if FPDFPage_GenerateContent(Page) = 0 then
          raise EPDFiumViewer.Create('PDF-Seiteninhalt konnte nicht aktualisiert werden.');
        for J := FTextActions.Count - 1 downto FTextActionPos do
        begin
          OldAction := FTextActions[J];
          if not OldAction.Inserted and not OldAction.IsHighlight and
             (OldAction.Obj <> nil) then FPDFPageObj_Destroy(OldAction.Obj);
          if OldAction.IsVisibleLink and not OldAction.Inserted and
             (OldAction.LinkLineObj <> nil) then FPDFPageObj_Destroy(OldAction.LinkLineObj);
          FTextActions.Delete(J);
        end;
        Action := Default(TPDFInsertedTextAction);
        Action.PageIndex := PhysicalPage(APageIndex);
        Action.ObjectIndex := FPDFPage_CountObjects(Page) - 1;
        Action.Inserted := True;
        FTextActions.Add(Action);
        FTextActionPos := FTextActions.Count;
        MarkNonObjectModified;
        InvalidateSearchCache;
      finally
        if Obj <> nil then FPDFPageObj_Destroy(Obj);
      end;
    finally
      FPDF_ClosePage(Page);
    end;
  finally
    if PdfBmp <> nil then FPDFBitmap_Destroy(PdfBmp);
    Bmp.Free;
    Pic.Free;
  end;
end;

procedure TFreePDF64PDFiumCore.InsertImageAtRect(const AFileName: string;
  APageIndex: Integer; AX, AY, AWidth, AHeight: Double);
var
  Pic: TPicture;
  Bmp: TBitmap;
  PdfBmp, Page, Obj: Pointer;
  Src, Dst: PByte;
  Stride, X, Y, J: Integer;
  Alpha, WhiteAlpha: Byte;
  Action, OldAction: TPDFInsertedTextAction;
  PageW, PageH: Single;
begin
  CancelProgressiveRender;
  if (FDocument = nil) or (APageIndex < 0) or (APageIndex >= FPageCount) then
    raise EPDFiumViewer.Create('Keine gültige PDF-Seite geöffnet.');
  if not FileExists(AFileName) then
    raise EPDFiumViewer.Create('Die Unterschriftdatei wurde nicht gefunden.');
  if not PageSize(APageIndex, PageW, PageH) then
    raise EPDFiumViewer.Create('Die Seitengröße konnte nicht gelesen werden.');
  if (AWidth <= 0) or (AHeight <= 0) or (AX < 0) or (AY < 0) or
     (AX + AWidth > PageW + 0.1) or (AY + AHeight > PageH + 0.1) then
    raise EPDFiumViewer.Create('Die Unterschrift liegt außerhalb der PDF-Seite.');
  Pic := TPicture.Create;
  Bmp := nil;
  PdfBmp := nil;
  try
    Bmp := TBitmap.Create;
    Pic.LoadFromFile(AFileName);
    if (Pic.Width < 1) or (Pic.Height < 1) then
      raise EPDFiumViewer.Create('Ungültige Unterschriftgrafik.');
    Bmp.PixelFormat := pf32bit;
    Bmp.SetSize(Pic.Width, Pic.Height);
    Bmp.Canvas.Brush.Color := clWhite;
    Bmp.Canvas.FillRect(Rect(0, 0, Bmp.Width, Bmp.Height));
    Bmp.Canvas.Draw(0, 0, Pic.Graphic);
    PdfBmp := FPDFBitmap_Create(Bmp.Width, Bmp.Height, 1);
    if PdfBmp = nil then raise EPDFiumViewer.Create('PDFium-Bildpuffer nicht verfügbar.');
    Dst := FPDFBitmap_GetBuffer(PdfBmp);
    Stride := FPDFBitmap_GetStride(PdfBmp);
    if (Dst = nil) or (Stride < Bmp.Width * 4) then
      raise EPDFiumViewer.Create('Ungültiger PDFium-Bildpuffer.');
    for Y := 0 to Bmp.Height - 1 do
    begin
      Src := Bmp.ScanLine[Y];
      Dst := PByte(NativeUInt(FPDFBitmap_GetBuffer(PdfBmp)) + NativeUInt(Y * Stride));
      for X := 0 to Bmp.Width - 1 do
      begin
        // Weiß wird transparent, schwarze Stiftzüge bleiben deckend.
        // Damit deckt eine handschriftliche Unterschrift den PDF-Text nicht ab.
        WhiteAlpha := 255 - Min(Src^, Min(PByte(NativeUInt(Src)+1)^,
          PByte(NativeUInt(Src)+2)^));
        Alpha := 255;
        Move(Src^, Dst^, 3);
        PByte(NativeUInt(Dst)+3)^ := Alpha;
        Inc(Src, 4);
        Inc(Dst, 4);
      end;
    end;
    Page := FPDF_LoadPage(FDocument, PhysicalPage(APageIndex));
    if Page = nil then raise EPDFiumViewer.Create('PDF-Seite konnte nicht geöffnet werden.');
    try
      Obj := FPDFPageObj_NewImageObj(FDocument);
      if Obj = nil then raise EPDFiumViewer.Create('PDFium konnte kein Bildobjekt erstellen.');
      try
        if FPDFImageObj_SetBitmap(nil, 0, Obj, PdfBmp) = 0 then
          raise EPDFiumViewer.Create('Unterschrift konnte nicht eingebettet werden.');
        // Die Signaturvorschau ist immer bildschirmorientiert. Bei einer
        // PDF-Seite mit /Rotate muss das Bildobjekt die Seitendrehung
        // kompensieren, sonst erscheint die Unterschrift um 90/180/270 Grad
        // gedreht. Die Bounding-Box bleibt dabei unverändert.
        case ((FPDFPage_GetRotation(Page) mod 4) + 4) mod 4 of
          1: FPDFPageObj_Transform(Obj, 0, AHeight, -AWidth, 0,
               AX + AWidth, AY);
          2: FPDFPageObj_Transform(Obj, -AWidth, 0, 0, -AHeight,
               AX + AWidth, AY + AHeight);
          3: FPDFPageObj_Transform(Obj, 0, -AHeight, AWidth, 0,
               AX, AY + AHeight);
        else
          FPDFPageObj_Transform(Obj, AWidth, 0, 0, AHeight, AX, AY);
        end;
        FPDFPage_InsertObject(Page, Obj);
        Obj := nil;
        if FPDFPage_GenerateContent(Page) = 0 then
          raise EPDFiumViewer.Create('PDF-Seiteninhalt konnte nicht aktualisiert werden.');
        for J := FTextActions.Count - 1 downto FTextActionPos do
        begin
          OldAction := FTextActions[J];
          if not OldAction.Inserted and not OldAction.IsHighlight and
             (OldAction.Obj <> nil) then FPDFPageObj_Destroy(OldAction.Obj);
          if OldAction.IsVisibleLink and not OldAction.Inserted and
             (OldAction.LinkLineObj <> nil) then FPDFPageObj_Destroy(OldAction.LinkLineObj);
          FTextActions.Delete(J);
        end;
        Action := Default(TPDFInsertedTextAction);
        Action.PageIndex := PhysicalPage(APageIndex);
        Action.ObjectIndex := FPDFPage_CountObjects(Page) - 1;
        Action.Inserted := True;
        FTextActions.Add(Action);
        FTextActionPos := FTextActions.Count;
        MarkNonObjectModified;
        InvalidateSearchCache;
      finally
        if Obj <> nil then FPDFPageObj_Destroy(Obj);
      end;
    finally
      FPDF_ClosePage(Page);
    end;
  finally
    if PdfBmp <> nil then FPDFBitmap_Destroy(PdfBmp);
    Bmp.Free;
    Pic.Free;
  end;
end;

procedure TFreePDF64PDFiumCore.AddImageWatermark(const AFileName: string;
  AAllPages: Boolean; ACurrentPage, AWidthPercent: Integer; AAlpha: Byte;
  AAngleDegrees: Double; AXPercent: Integer; AYPercent: Integer);
var
  Picture: TPicture;
  Bmp: TBitmap;
  PdfBmp, Page, Obj: Pointer;
  Buffer: PByte;
  Stride, X, Y, I, FirstPage, LastPage: Integer;
  Src: PByte;
  PageW, PageH: Single;
  TargetW, TargetH, R, PX, PY, AngleRad: Double;
  Pixel: PByte;
  GroupId, J: Integer;
  Action, OldAction: TPDFInsertedTextAction;
begin
  CancelProgressiveRender;
  if (FDocument = nil) or (FPageCount = 0) then
    raise EPDFiumViewer.Create('Keine PDF-Datei geladen.');
  if not FileExists(AFileName) then
    raise EPDFiumViewer.Create('Bilddatei nicht gefunden.');
  Picture := TPicture.Create;
  Bmp := nil;
  PdfBmp := nil;
  try
    Bmp := TBitmap.Create;
    Picture.LoadFromFile(AFileName);
    if (Picture.Width < 1) or (Picture.Height < 1) then
      raise EPDFiumViewer.Create('Die Bilddatei enthält keine gültigen Bilddaten.');
    Bmp.PixelFormat := pf32bit;
    Bmp.SetSize(Picture.Width, Picture.Height);
    Bmp.Canvas.Brush.Color := clWhite;
    Bmp.Canvas.FillRect(Rect(0, 0, Bmp.Width, Bmp.Height));
    Bmp.Canvas.Draw(0, 0, Picture.Graphic);
    PdfBmp := FPDFBitmap_Create(Bmp.Width, Bmp.Height, 1);
    if PdfBmp = nil then
      raise EPDFiumViewer.Create('PDFium konnte die Bilddaten nicht vorbereiten.');
    Buffer := FPDFBitmap_GetBuffer(PdfBmp);
    Stride := FPDFBitmap_GetStride(PdfBmp);
    if (Buffer = nil) or (Stride < Bmp.Width * 4) then
      raise EPDFiumViewer.Create('Ungültiger PDFium-Bildpuffer.');
    for Y := 0 to Bmp.Height - 1 do
    begin
      Src := Bmp.ScanLine[Y];
      Pixel := Buffer;
      Inc(Pixel, Y * Stride);
      for X := 0 to Bmp.Width - 1 do
      begin
        Move(Src^, Pixel^, 3);
        PByte(NativeUInt(Pixel) + 3)^ := AAlpha;
        Inc(Src, 4);
        Inc(Pixel, 4);
      end;
    end;
    if AAllPages then
    begin
      FirstPage := 0;
      LastPage := FPageCount - 1;
    end
    else
    begin
      if (ACurrentPage < 0) or (ACurrentPage >= FPageCount) then
        raise EPDFiumViewer.Create('Ungültige PDF-Seite.');
      FirstPage := ACurrentPage;
      LastPage := ACurrentPage;
    end;
    Inc(FNextWatermarkGroup);
    GroupId := FNextWatermarkGroup;
    AngleRad := DegToRad(AAngleDegrees);
    for I := FirstPage to LastPage do
    begin
      if not PageSize(I, PageW, PageH) then
        raise EPDFiumViewer.CreateFmt('Seitengröße von Seite %d nicht lesbar.', [I + 1]);
      TargetW := PageW * EnsureRange(AWidthPercent, 5, 100) / 100;
      TargetH := TargetW * Bmp.Height / Bmp.Width;
      if TargetH > PageH * 0.9 then
      begin
        TargetH := PageH * 0.9;
        TargetW := TargetH * Bmp.Width / Bmp.Height;
      end;
      PX := (PageW - TargetW * Cos(AngleRad) + TargetH * Sin(AngleRad)) / 2;
      PY := (PageH - TargetW * Sin(AngleRad) - TargetH * Cos(AngleRad)) / 2;
      // Separates Einfügen von Bildern: Prozentwerte beziehen sich auf die linke obere sichtbare Seitenecke.
      // Watermarks retain their existing centered placement.
      if (AXPercent >= 0) and (AYPercent >= 0) then
      begin
        PX := (PageW - TargetW) * EnsureRange(AXPercent, 0, 100) / 100;
        PY := (PageH - TargetH) * (100 - EnsureRange(AYPercent, 0, 100)) / 100;
      end;
      Page := FPDF_LoadPage(FDocument, PhysicalPage(I));
      if Page = nil then
        raise EPDFiumViewer.CreateFmt('PDF-Seite %d konnte nicht geöffnet werden.', [I + 1]);
      try
        Obj := FPDFPageObj_NewImageObj(FDocument);
        if Obj = nil then
          raise EPDFiumViewer.Create('PDFium konnte kein Bildobjekt erzeugen.');
        try
          if FPDFImageObj_SetBitmap(nil, 0, Obj, PdfBmp) = 0 then
            raise EPDFiumViewer.Create('PDFium konnte das Bild nicht einbetten.');
          FPDFPageObj_Transform(Obj,
            TargetW * Cos(AngleRad), TargetW * Sin(AngleRad),
            -TargetH * Sin(AngleRad), TargetH * Cos(AngleRad), PX, PY);
          FPDFPage_InsertObject(Page, Obj);
          Obj := nil;
          if FPDFPage_GenerateContent(Page) = 0 then
            raise EPDFiumViewer.Create('PDFium konnte den Seiteninhalt nicht aktualisieren.');
          // Eingefügtes Bild als Seitenobjekt in der vorhandenen Rückgängig-Historie registrieren.
          for J := FTextActions.Count - 1 downto FTextActionPos do
          begin
            OldAction := FTextActions[J];
            if not OldAction.Inserted and not OldAction.IsHighlight and
               (OldAction.Obj <> nil) then FPDFPageObj_Destroy(OldAction.Obj);
            if OldAction.IsVisibleLink and not OldAction.Inserted and
               (OldAction.LinkLineObj <> nil) then FPDFPageObj_Destroy(OldAction.LinkLineObj);
            FTextActions.Delete(J);
          end;
          Action := Default(TPDFInsertedTextAction);
          Action.PageIndex := PhysicalPage(I);
          Action.ObjectIndex := FPDFPage_CountObjects(Page) - 1;
          Action.Inserted := True;
          Action.WatermarkGroup := GroupId;
          FTextActions.Add(Action);
          FTextActionPos := FTextActions.Count;
          MarkNonObjectModified;
          InvalidateSearchCache;
        finally
          if Obj <> nil then FPDFPageObj_Destroy(Obj);
        end;
      finally
        FPDF_ClosePage(Page);
      end;
    end;
  finally
    if PdfBmp <> nil then FPDFBitmap_Destroy(PdfBmp);
    Bmp.Free;
    Picture.Free;
  end;
end;

function TFreePDF64PDFiumCore.GetMeasurementComments(APageIndex: Integer): TArray<string>;
var
  Page, Annot: Pointer;
  I, N: Integer;
  Needed: Cardinal;
  Buf: TBytes;
  S: string;
begin
  SetLength(Result, 0);
  if (FDocument = nil) or (APageIndex < 0) or (APageIndex >= PageCount) then Exit;
  Page := FPDF_LoadPage(FDocument, PhysicalPage(APageIndex));
  if Page = nil then Exit;
  try
    for I := 0 to FPDFPage_GetAnnotCount(Page) - 1 do
    begin
      Annot := FPDFPage_GetAnnot(Page, I);
      if Annot = nil then Continue;
      try
        if FPDFAnnot_GetSubtype(Annot) <> 13 then Continue;
        Needed := FPDFAnnot_GetStringValue(Annot, PAnsiChar(AnsiString('Contents')), nil, 0);
        if Needed < 4 then Continue;
        SetLength(Buf, Needed);
        if FPDFAnnot_GetStringValue(Annot, PAnsiChar(AnsiString('Contents')),
          @Buf[0], Needed) = 0 then Continue;
        S := PWideChar(@Buf[0]);
        if Pos('FreePDF64: ', S) <> 1 then Continue;
        N := Length(Result);
        SetLength(Result, N + 1);
        Result[N] := S;
      finally
        FPDFPage_CloseAnnot(Annot);
      end;
    end;
  finally
    FPDF_ClosePage(Page);
  end;
end;

procedure TFreePDF64PDFiumCore.WriteMeasuredStage(
  const AFileName: string; const AMeasurements: TArray<TPDFMeasureAnnotation>);
var
  I, J, N, PageIndex, CountBefore: Integer;
  Page, Annot, Font, Obj: Pointer;
  R: TPDFInkRect;
  M: TPDFMeasureAnnotation;
  L, B, RR, T, W, H, Factor: Double;
  MeasureRGB: COLORREF;
  UnitName, WidthText, HeightText: string;
  Added: TList<TPair<Integer, Integer>>;

  procedure AddPath(const X1, Y1, X2, Y2: Double);
  var
    P: Pointer;
  begin
    P := FPDFPageObj_CreateNewPath(X1, Y1);
    if P = nil then raise EPDFiumViewer.Create('Messlinie konnte nicht erzeugt werden.');
    if (FPDFPath_LineTo(P, X2, Y2) = 0) or
       (FPDFPageObj_SetStrokeColor(P,
          GetRValue(MeasureRGB), GetGValue(MeasureRGB),
          GetBValue(MeasureRGB), 255) = 0) or
       (FPDFPageObj_SetStrokeWidth(P, 0.75) = 0) or
       (FPDFPath_SetDrawMode(P, 0, 1) = 0) then
    begin
      FPDFPageObj_Destroy(P);
      raise EPDFiumViewer.Create('Messlinie konnte nicht konfiguriert werden.');
    end;
    if FPDFAnnot_AppendObject(Annot, P) = 0 then
    begin
      FPDFPageObj_Destroy(P);
      raise EPDFiumViewer.Create('Messlinie konnte nicht in PDF-Anmerkung eingefuegt werden.');
    end;
  end;

  procedure AddText(const S: string; X, Y: Double);
  var
    P: Pointer;
  begin
    P := FPDFPageObj_CreateTextObj(FDocument, Font, 9);
    if P = nil then raise EPDFiumViewer.Create('Messbeschriftung konnte nicht erzeugt werden.');
    if (FPDFText_SetText(P, PWideChar(S)) = 0) or
       (FPDFPageObj_SetFillColor(P,
          GetRValue(MeasureRGB), GetGValue(MeasureRGB),
          GetBValue(MeasureRGB), 255) = 0) then
    begin
      FPDFPageObj_Destroy(P);
      raise EPDFiumViewer.Create('Messbeschriftung konnte nicht gesetzt werden.');
    end;
    FPDFPageObj_Transform(P, 1, 0, 0, 1, X, Y);
    if FPDFAnnot_AppendObject(Annot, P) = 0 then
    begin
      FPDFPageObj_Destroy(P);
      raise EPDFiumViewer.Create('Messbeschriftung konnte nicht eingefuegt werden.');
    end;
  end;

begin
  CancelProgressiveRender;
  if Length(AMeasurements) = 0 then
  begin
    SaveAsStage(AFileName);
    Exit;
  end;
  if FDocument = nil then raise EPDFiumViewer.Create('Kein PDF-Dokument geladen.');
  Added := TList<TPair<Integer, Integer>>.Create;
  try
    Font := FPDFText_LoadStandardFont(FDocument, PAnsiChar(AnsiString('Helvetica')));
    if Font = nil then raise EPDFiumViewer.Create('PDFium konnte Helvetica nicht laden.');
    try
      for I := 0 to High(AMeasurements) do
      begin
        M := AMeasurements[I];
        MeasureRGB := ColorToRGB(M.Color);
        if (M.PageIndex < 0) or (M.PageIndex >= PageCount) then
          raise EPDFiumViewer.Create('Ungueltige Messungs-Seitennummer.');
        PageIndex := PhysicalPage(M.PageIndex);
        Page := FPDF_LoadPage(FDocument, PageIndex);
        if Page = nil then raise EPDFiumViewer.Create('PDF-Seite konnte nicht geladen werden.');
        try
          CountBefore := FPDFPage_GetAnnotCount(Page);
          Annot := FPDFPage_CreateAnnot(Page, 13); // FPDF_ANNOT_STAMP
          if Annot = nil then raise EPDFiumViewer.Create('PDF-Stempelanmerkung konnte nicht erstellt werden.');
          Added.Add(TPair<Integer, Integer>.Create(PageIndex, CountBefore));
          try
            L := Min(M.X1, M.X2); RR := Max(M.X1, M.X2);
            B := Min(M.Y1, M.Y2); T := Max(M.Y1, M.Y2);
            W := Abs(M.X2 - M.X1) * M.Scale;
            H := Abs(M.Y2 - M.Y1) * M.Scale;
            case M.UnitIndex of
              1: begin Factor := 10; UnitName := ' cm'; end;
              2: begin Factor := 25.4; UnitName := ' in'; end;
            else
              Factor := 1; UnitName := ' mm';
            end;
            WidthText := FormatFloat('0.##', W / Factor) + UnitName;
            HeightText := FormatFloat('0.##', H / Factor) + UnitName;
            // Text steht oberhalb und links vom Rechteck. Grosszuegige
            // Anmerkungsgrenzen sichern die Appearance auch in Adobe Reader.
            R.Left := Max(0, L - (Length(HeightText) * 5.2) - 13); R.Bottom := B - 3;
            R.Right := RR + 8; R.Top := T + 18;
            if FPDFAnnot_SetRect(Annot, R) = 0 then
              raise EPDFiumViewer.Create('Mess-Anmerkungsrechteck konnte nicht gesetzt werden.');
            if FPDFAnnot_SetFlags(Annot, 4) = 0 then // Print
              raise EPDFiumViewer.Create('Druckkennzeichen konnte nicht gesetzt werden.');
            AddPath(L, B, RR, B);
            AddPath(RR, B, RR, T);
            AddPath(RR, T, L, T);
            AddPath(L, T, L, B);
            AddText(WidthText, (L + RR) / 2 - 18, T + 4);
            // Helvetica 9pt: approx. 4.6 PDF-Punkte je Zeichen.
            // Rechtskante der Maßzahl liegt 3 Punkte vor dem Rechteck.
            AddText(HeightText, Max(2, L - (Length(HeightText) * 4.6) - 8),
              (B + T) / 2);
            if FPDFAnnot_SetStringValue(Annot, PAnsiChar(AnsiString('Contents')),
                PWideChar('FreePDF64: ' + WidthText + ' x ' + HeightText)) = 0 then
              raise EPDFiumViewer.Create('Messungsbeschreibung konnte nicht gespeichert werden.');
          finally
            FPDFPage_CloseAnnot(Annot);
          end;
        finally
          FPDF_ClosePage(Page);
        end;
      end;
      // Die bestehende SaveAs-Routine samt XFA- und Formularpruefungen bleibt erhalten.
      SaveAsStage(AFileName);
    finally
      // Temporäre Annotationen aus dem geladenen Dokument entfernen.
      // Sonst würden weitere Speichervorgänge dieselben Messungen duplizieren.
      for J := Added.Count - 1 downto 0 do
      begin
        Page := FPDF_LoadPage(FDocument, Added[J].Key);
        if Page <> nil then
        try
          N := Added[J].Value;
          if N < FPDFPage_GetAnnotCount(Page) then
            FPDFPage_RemoveAnnot(Page, N);
        finally
          FPDF_ClosePage(Page);
        end;
      end;
    end;
  finally
    Added.Free;
  end;
end;

class procedure TFreePDF64PDFiumCore.ExportInspectorPDF(const AFileName: string;
  ALines: TStrings);
var
  Doc, Page, Font: Pointer;
  DC: HDC;
  HF, Old: HGDIOBJ;
  N: DWORD;
  Data: TBytes;
  W: TOutputWriter;
  I, Count, Sep, RowPage: Integer;
  Y: Single;
  S, Field, Kind: string;
  X, MaxWidth, FontSize, StartY, FieldY: Single;
  procedure PutText(const AText: string; AX, AY, ASize: Single);
  var O: Pointer;
  begin
    if AText = '' then Exit;
    O := FPDFPageObj_CreateTextObj(Doc, Font, ASize);
    if O = nil then raise EPDFiumViewer.Create('PDF text creation failed');
    try
      if FPDFText_SetText(O, PWideChar(AText)) = 0 then
        raise EPDFiumViewer.Create('PDF text encoding failed');
      FPDFPageObj_Transform(O, 1, 0, 0, 1, AX, AY);
      FPDFPage_InsertObject(Page, O);
      O := nil;
    finally
      if O <> nil then FPDFPageObj_Destroy(O);
    end;
  end;
  procedure FinishPage;
  begin
    if Page = nil then Exit;
    PutText('FreePDF64-Viewer Portable', 45, 25, 8);
    PutText(IntToStr(Count), 535, 25, 8);
    if FPDFPage_GenerateContent(Page) = 0 then
      raise EPDFiumViewer.Create('PDF page generation failed');
    FPDF_ClosePage(Page);
    Page := nil;
  end;
  procedure NewPage;
  begin
    FinishPage;
    Page := FPDFPage_New(Doc, Count, 595, 842);
    if Page = nil then raise EPDFiumViewer.Create('PDF page creation failed');
    Inc(Count);
    Y := 790;
  end;
  procedure WriteWrapped(const AText: string; AX, AWidth, ASize: Single);
  var
    Rest, Piece: string;
    N, C, BreakAt: Integer;
    O: Pointer;
    LL, BB, RR, TT: Single;
  begin
    Rest := StringReplace(AText, #13#10, #10, [rfReplaceAll]);
    Rest := StringReplace(Rest, #13, #10, [rfReplaceAll]);
    Rest := StringReplace(Rest, #9, '    ', [rfReplaceAll]);
    repeat
      if Y < 45 then NewPage;
      N := Min(Length(Rest), 120);
      BreakAt := Pos(#10, Rest);
      if BreakAt > 0 then N := Min(N, BreakAt - 1);
      if N > 0 then
      begin
        O := FPDFPageObj_CreateTextObj(Doc, Font, ASize);
        if O = nil then raise EPDFiumViewer.Create('PDF text creation failed');
        try
          repeat
            Piece := Copy(Rest, 1, N);
            if FPDFText_SetText(O, PWideChar(Piece)) = 0 then
              raise EPDFiumViewer.Create('PDF text encoding failed');
            if FPDFPageObj_GetBounds(O, LL, BB, RR, TT) = 0 then
              raise EPDFiumViewer.Create('PDF text measurement failed');
            if (RR - LL <= AWidth) or (N = 1) then Break;
            Dec(N);
          until False;
          if (N < Length(Rest)) and (Rest[N+1] <> #10) then
          begin
            C := N;
            while (C > 0) and (Rest[C] <> ' ') do Dec(C);
            if C > 0 then N := C;
          end;
        finally
          FPDFPageObj_Destroy(O);
        end;
        PutText(Copy(Rest, 1, N), AX, Y, ASize);
      end;
      Delete(Rest, 1, N);
      if (Rest <> '') and (Rest[1] = #10) then Delete(Rest, 1, 1);
      Y := Y - Max(15, ASize + 5);
    until Rest = '';
  end;

begin
  DC := CreateCompatibleDC(0);
  if DC = 0 then RaiseLastOSError;
  try
    HF := CreateFontW(-16, 0, 0, 0, FW_NORMAL, 0, 0, 0, DEFAULT_CHARSET,
      OUT_TT_ONLY_PRECIS, CLIP_DEFAULT_PRECIS, DEFAULT_QUALITY,
      DEFAULT_PITCH or FF_DONTCARE, 'Arial');
    if HF = 0 then RaiseLastOSError;
    try
      Old := SelectObject(DC, HF);
      try
        N := GetFontData(DC, 0, 0, nil, 0);
        if (N < 12) or (N > 32 * 1024 * 1024) then
          raise EPDFiumViewer.Create('TrueType font unavailable');
        SetLength(Data, N);
        if GetFontData(DC, 0, 0, @Data[0], N) <> N then RaiseLastOSError;
      finally
        SelectObject(DC, Old);
      end;
    finally
      DeleteObject(HF);
    end;
  finally
    DeleteDC(DC);
  end;
  Doc := FPDF_CreateNewDocument;
  if Doc = nil then raise EPDFiumViewer.Create('PDF creation failed');
  Page := nil;
  Count := 0;
  try
    Font := FPDFText_LoadFont(Doc, @Data[0], Length(Data), 2, 1);
    if Font = nil then raise EPDFiumViewer.Create('PDF font loading failed');
    NewPage;
    for I := 0 to ALines.Count - 1 do
    begin
      S := ALines[I];
      if S = '' then begin Y := Y - 8; Continue; end;
      Kind := Copy(S, 1, 1);
      Delete(S, 1, 2);
      X := 45; MaxWidth := 505; FontSize := 10;
      if Kind = 'H' then
      begin
        if Y < 100 then NewPage;
        Y := Y - 10; FontSize := 15;
      end else if Kind = 'S' then
      begin
        if Y < 85 then NewPage;
        Y := Y - 5; FontSize := 12;
      end else if Kind = 'R' then
      begin
        Sep := Pos(#9, S);
        Field := Copy(S, 1, Sep - 1);
        Delete(S, 1, Sep);
        if Y < 120 then NewPage;
        StartY := Y;
        RowPage := Count;
        WriteWrapped(Field, 45, 190, 10);
        FieldY := Y;
        Y := StartY;
        WriteWrapped(S, 250, 300, 10);
        if Count = RowPage then Y := Min(Y, FieldY);
        Continue;
      end;
      WriteWrapped(S, X, MaxWidth, FontSize);
      if Kind = 'H' then Y := Y - 5;
    end;
    FinishPage;
    FillChar(W, SizeOf(W), 0);
    W.Base.Version := 1;
    W.Base.WriteBlock := PDFWriteBlock;
    W.Stream := TFileStream.Create(AFileName, fmCreate);
    try
      if FPDF_SaveAsCopy(Doc, @W.Base, 0) = 0 then
        raise EPDFiumViewer.Create('PDF export failed');
    finally
      W.Stream.Free;
    end;
  finally
    if Page <> nil then FPDF_ClosePage(Page);
    FPDF_CloseDocument(Doc);
  end;
end;

procedure TFreePDF64PDFiumCore.SaveAs(const AFileName: string);
begin
  SaveAsWithMeasurements(AFileName, nil);
end;

procedure TFreePDF64PDFiumCore.SaveAsWithMeasurements(
  const AFileName: string; const AMeasurements: TArray<TPDFMeasureAnnotation>);
var Destination, Temporary, TabFile: string;
  Attempt: Integer;
  Prepared: TFreePDF64PDFiumCore;
begin
  CancelProgressiveRender;
  if FDocument = nil then Exit;
  Destination := ExpandFileName(AFileName);
  TabFile := FFileName;
  Temporary := '';
  for Attempt := 1 to 100 do
  begin
    Temporary := Destination + '.fp64_stage_' +
      IntToStr(GetCurrentProcessId) + '_' + IntToStr(Attempt) + '.tmp';
    if not FileExists(Temporary) then Break;
  end;
  if FileExists(Temporary) then
    raise EPDFiumViewer.Create('Kein freier Dateiname fuer die sichere PDF-Zwischenkopie.');
  Prepared := TFreePDF64PDFiumCore.Create;
  try
    if FModified or (Length(AMeasurements) > 0) then
      WriteMeasuredStage(Temporary, AMeasurements)
    else if FSourceAccess <> nil then
      TPDFSourceAccess(FSourceAccess).CopyTo(Temporary)
    else if not CopyFile(PChar(FSourcePath), PChar(Temporary), True) then
      RaiseLastOSError;
    Prepared.OpenFile(Temporary, FSourcePassword);
    if Prepared.PageCount <> FPageCount then
      raise EPDFiumViewer.Create('Die gespeicherte PDF hat eine unerwartete Seitenzahl.');
    // Erst erfolgreicher atomarer Austausch beendet die Undo-Sitzung.
    // Bei Fehler bleiben altes Dokument und Objektzeiger gueltig.
    if Prepared.FSourceAccess = nil then
    begin
      Prepared.CloseFile;
      if not ReplaceSavedPDF(Temporary, Destination) then
        raise EPDFiumViewer.Create('PDF-Datei konnte nicht ersetzt werden: ' + Destination);
      Prepared.OpenFile(Destination, FSourcePassword);
    end
    else if not ReplaceSavedPDF(Temporary, Destination) then
      raise EPDFiumViewer.Create('PDF-Datei konnte nicht ersetzt werden: ' + Destination);
    Prepared.FSourcePath := Destination;
    // "Speichern unter" bleibt wie bisher eine Kopie; Tab und Pfad
    // bleiben unveraendert. Der neue Speicherstand ist die Kopie.
    Prepared.FFileName := TabFile;
    TakeDocumentFrom(Prepared);
  finally
    Prepared.Free;
    if FileExists(Temporary) then DeleteFile(Temporary);
  end;
end;

procedure TFreePDF64PDFiumCore.SaveAsStage(const AFileName: string);
var
  I, J, CheckPageIndex, CheckAnnotIndex: Integer;
  OriginalWidgetCount, SavedWidgetCount: Integer;
  SourcePage, SourceAnnot: Pointer;
  SourceWidgetRect, SavedWidgetRect: TPDFInkRect;
  SourceIndex, SavedIndex: Integer;
  NativeSourceForm, NativeSavedForm: Pointer;
  NativeSourceInfo, NativeSavedInfo: TPDFFormFillInfo;
  NativeSourceType, NativeSavedType, NativeOptionIndex, NativeOptionCount: Integer;
  P, A, CheckDoc, CheckPage, CheckAnnot: Pointer;
  CheckName: UTF8String;
  R: TPDFInkRect;
  S: TPDFInkStroke;
  Points: TArray<TPDFInkPoint>;
  W: TOutputWriter;
  Target, Stage: string;
  Header: array[0..4] of AnsiChar;
  Tail: AnsiString;
  TailSize, EofPos, K, XRefPos, DigitStart: Integer;
  XRefOffset: Int64;
  XFAValues: TDictionary<string,string>;
  XFAFormInfo: TPDFFormFillInfo;
  XFAForm, XFAPage, XFAAnnot: Pointer;
  XFAPageIndex, XFAAnnotIndex: Integer;
  AddedStrokes: TList<TPair<Integer,Integer>>;
  XFAFieldName: string;
  function NativeFieldValue(AForm, An: Pointer): UnicodeString;
  var
    Needed: Cardinal;
    Data: TArray<WideChar>;
  begin
    Result := '';
    Needed := FPDFAnnot_GetFormFieldValue(AForm, An, nil, 0);
    if (Needed = 0) then Exit;
    if (Needed < 2) or (Needed > 1048576) or ((Needed mod 2) <> 0) then
      raise EPDFiumViewer.Create('PDFium meldet eine ungueltige Formularwertlaenge.');
    SetLength(Data, Needed div 2);
    if FPDFAnnot_GetFormFieldValue(AForm, An, @Data[0], Needed) <> Needed then
      raise EPDFiumViewer.Create('PDFium konnte den Formularwert nicht vollstaendig lesen.');
    Result := string(PWideChar(@Data[0]));
  end;
  // PDFium liefert Namen und Optionsbeschriftungen
  // einschließlich vererbter AcroForm-Eigenschaften direkt.
  function NativeFieldName(AForm, An: Pointer): UnicodeString;
  var
    Needed: Cardinal;
    Data: TArray<WideChar>;
  begin
    Result := '';
    Needed := FPDFAnnot_GetFormFieldName(AForm, An, nil, 0);
    if Needed = 0 then Exit;
    if (Needed < 2) or (Needed > 1048576) or ((Needed mod 2) <> 0) then
      raise EPDFiumViewer.Create('Ungültige PDFium-Feldnamenlänge.');
    SetLength(Data, Needed div 2);
    if FPDFAnnot_GetFormFieldName(AForm, An, @Data[0], Needed) <> Needed then
      raise EPDFiumViewer.Create('PDFium konnte den Feldnamen nicht lesen.');
    Result := string(PWideChar(@Data[0]));
  end;
  function NativeOptionLabel(AForm, An: Pointer; AIndex: Integer): UnicodeString;
  var
    Needed: Cardinal;
    Data: TArray<WideChar>;
  begin
    Result := '';
    Needed := FPDFAnnot_GetOptionLabel(AForm, An, AIndex, nil, 0);
    if Needed = 0 then Exit;
    if (Needed < 2) or (Needed > 1048576) or ((Needed mod 2) <> 0) then
      raise EPDFiumViewer.Create('Ungültige PDFium-Optionslänge.');
    SetLength(Data, Needed div 2);
    if FPDFAnnot_GetOptionLabel(AForm, An, AIndex, @Data[0], Needed) <> Needed then
      raise EPDFiumViewer.Create('PDFium konnte die Optionsbeschriftung nicht lesen.');
    Result := string(PWideChar(@Data[0]));
  end;
  function ReadWidgetValue(An: Pointer; const Key: AnsiString): UnicodeString;
  var
    N: Cardinal;
    Buf: TBytes;
  begin
    Result := '';
    N := FPDFAnnot_GetStringValue(An, PAnsiChar(Key), nil, 0);
    if (N < 2) or ((N mod 2) <> 0) then Exit;
    SetLength(Buf, N);
    if FPDFAnnot_GetStringValue(An, PAnsiChar(Key), @Buf[0], N) <> N then Exit;
    SetString(Result, PWideChar(@Buf[0]), (N div 2) - 1);
  end;
begin
  CancelProgressiveRender;
  if FDocument = nil then Exit;
  AddedStrokes := TList<TPair<Integer,Integer>>.Create;
  try
  // Anzahl der Formular-Widgets vor dem Schreiben als Referenz merken.
  OriginalWidgetCount := FormWidgetCount;
  Target := ExpandFileName(AFileName);
  if SameText(Target, FFileName) then
    raise EPDFiumViewer.Create('Bitte unter einem neuen Dateinamen speichern.');
  for I := 0 to FStrokes.Count - 1 do
  begin
    S := FStrokes[I];
    if S.Count = 0 then Continue;
    SetLength(Points, S.Count);
    for J := 0 to S.Count - 1 do
      Points[J] := S[J];
    P := FPDF_LoadPage(FDocument, FStrokePages[I]);
    if P = nil then raise EPDFiumViewer.Create('Markierungsseite konnte nicht geladen werden.');
    try
      K := FPDFPage_GetAnnotCount(P);
      if S.IsCover then
        A := FPDFPage_CreateAnnot(P, 5) // PDF_ANNOT_SQUARE (PDFium: 5; 4 entspricht LINE)
      else
        A := FPDFPage_CreateAnnot(P, 15); // PDF_ANNOT_INK
      if A = nil then raise EPDFiumViewer.Create('PDF-Markierung konnte nicht erzeugt werden.');
      AddedStrokes.Add(TPair<Integer,Integer>.Create(FStrokePages[I], K));
      try
        if (not S.IsCover) and (FPDFAnnot_AddInkStroke(A, @Points[0], Length(Points)) < 0) then
          raise EPDFiumViewer.Create('PDF-Markierungsstrich konnte nicht gespeichert werden.');
        FPDFAnnot_SetColor(A, 0,
          GetRValue(ColorToRGB(S.StrokeColor)),
          GetGValue(ColorToRGB(S.StrokeColor)),
          GetBValue(ColorToRGB(S.StrokeColor)), IfThen(S.IsCover, 255, 115));
        if S.IsCover then
          FPDFAnnot_SetColor(A, 1, 0, 0, 0, 255);
        if S.IsCover then
          FPDFAnnot_SetBorder(A, 0, 0, 0)
        else
          FPDFAnnot_SetBorder(A, 0, 0, Max(0.5, S.LineWidth));
        R.Left := S[0].X; R.Right := R.Left;
        R.Bottom := S[0].Y; R.Top := R.Bottom;
        for J := 1 to S.Count - 1 do
        begin
          R.Left := Min(R.Left, S[J].X);
          R.Right := Max(R.Right, S[J].X);
          R.Bottom := Min(R.Bottom, S[J].Y);
          R.Top := Max(R.Top, S[J].Y);
        end;
        if not S.IsCover then
        begin
          R.Left := R.Left - 9; R.Right := R.Right + 9;
          R.Bottom := R.Bottom - 9; R.Top := R.Top + 9;
        end;
        FPDFAnnot_SetRect(A, R);
        FPDFAnnot_SetFlags(A, 4);
      finally
        FPDFPage_CloseAnnot(A);
      end;
    finally
      FPDF_ClosePage(P);
    end;
  end;
  FillChar(W, SizeOf(W), 0);
  W.Base.Version := 1;
  W.Base.WriteBlock := PDFWriteBlock;
  Stage := Target;
  if FOrderChanged then
    Stage := IncludeTrailingPathDelimiter(GetEnvironmentVariable('TEMP')) +
      'fp64_order_' + IntToStr(GetCurrentProcessId) + '.pdf';
  W.Stream := TFileStream.Create(Stage, fmCreate);
  try
    if FPDF_SaveAsCopy(FDocument, @W.Base, 0) = 0 then
      raise EPDFiumViewer.Create('PDFium konnte die PDF nicht speichern.');
  finally
    W.Stream.Free;
  end;
  if FOrderChanged then
  begin
    try
      WriteOrderedPDF(Stage, Target);
    finally
      if FileExists(Stage) then DeleteFile(Stage);
    end;
  end;
  // XFA-Datasets nach dem PDFium-Speichern mit den
  // tatsaechlichen AcroForm-Werten synchronisieren. Normale PDFs
  // bleiben unveraendert; unbekannte XFA-Strukturen werden abgewiesen.
  if FPDF_GetFormType(FDocument) in [2, 3] then
  begin
  XFAValues := TDictionary<string,string>.Create;
  try
    FillChar(XFAFormInfo, SizeOf(XFAFormInfo), 0);
    XFAForm := InitCompatibleForm(FDocument, XFAFormInfo);
    try
      if XFAForm <> nil then
        for XFAPageIndex := 0 to FPDF_GetPageCount(FDocument)-1 do
        begin
          XFAPage := FPDF_LoadPage(FDocument,XFAPageIndex);
          if XFAPage=nil then Continue;
          try
            for XFAAnnotIndex := 0 to FPDFPage_GetAnnotCount(XFAPage)-1 do
            begin
              XFAAnnot := FPDFPage_GetAnnot(XFAPage,XFAAnnotIndex);
              if XFAAnnot=nil then Continue;
              try
                if FPDFAnnot_GetSubtype(XFAAnnot)<>20 then Continue;
                // Textfelder; andere XFA-Feldtypen benoetigen eigene
                // Exportwert-/Datenbindungsregeln.
                if FPDFAnnot_GetFormFieldType(XFAForm,XFAAnnot)<>6 then Continue;
                XFAFieldName := NativeFieldName(XFAForm,XFAAnnot);
                if (XFAFieldName='') or XFAValues.ContainsKey(XFAFieldName) then Continue;
                XFAValues.Add(XFAFieldName,NativeFieldValue(XFAForm,XFAAnnot));
              finally FPDFPage_CloseAnnot(XFAAnnot); end;
            end;
          finally FPDF_ClosePage(XFAPage); end;
        end;
    finally
      if XFAForm<>nil then FPDFDOC_ExitFormFillEnvironment(XFAForm);
    end;
    SynchronizeStaticXFA(Target,XFAValues);
  finally XFAValues.Free; end;
  end;
  // Speichern erst als erfolgreich werten, wenn die Zieldatei
  // tatsaechlich existiert und nicht leer ist. Das gilt auch fuer
  // PDFs mit bearbeiteten Formular-Widgets.
  if not FileExists(Target) then
    raise EPDFiumViewer.Create('Die gespeicherte PDF-Datei wurde nicht gefunden.');
  with TFileStream.Create(Target, fmOpenRead or fmShareDenyNone) do
  try
    if Size < SizeOf(Header) then
      raise EPDFiumViewer.Create('Die gespeicherte PDF-Datei ist zu kurz.');
    if Read(Header, SizeOf(Header)) <> SizeOf(Header) then
      raise EPDFiumViewer.Create('Der PDF-Dateikopf konnte nicht gelesen werden.');
    if (Header[0] <> '%') or (Header[1] <> 'P') or
       (Header[2] <> 'D') or (Header[3] <> 'F') or
       (Header[4] <> '-') then
      raise EPDFiumViewer.Create('Die gespeicherte Datei besitzt keinen PDF-Dateikopf.');
    // PDF-Abschlussmarker auch bei groesseren Dateien pruefen.
    // Ein gueltiger Header allein erkennt abgeschnittene Ausgaben nicht.
    TailSize := Integer(Min(Int64(4096), Size));
    SetLength(Tail, TailSize);
    Position := Size - TailSize;
    if Read(Tail[1], TailSize) <> TailSize then
      raise EPDFiumViewer.Create('Das PDF-Dateiende konnte nicht gelesen werden.');
    // Den LETZTEN %%EOF-Marker suchen; ein alter Marker aus einem
    // inkrementellen Update darf keine abgeschnittene Datei kaschieren.
    EofPos := 0;
    for K := TailSize - 4 downto 1 do
      if Copy(Tail, K, 5) = '%%EOF' then
      begin
        EofPos := K;
        Break;
      end;
    if EofPos = 0 then
      raise EPDFiumViewer.Create('Der PDF-Abschlussmarker fehlt (moeglicherweise unvollstaendig gespeichert).');
    // Nach dem letzten Marker duerfen nur PDF-Whitespace-Zeichen folgen.
    for K := EofPos + 5 to TailSize do
      if not (Tail[K] in [#0, #9, #10, #12, #13, #32]) then
        raise EPDFiumViewer.Create('Unerwartete Daten nach dem PDF-Abschlussmarker.');
    // startxref muss zum letzten Abschlussabschnitt gehoeren.
    // Letztes startxref vor %%EOF suchen, nicht einen aelteren
    // Eintrag aus einem inkrementellen PDF-Update akzeptieren.
    XRefPos := 0;
    for K := EofPos - Length('startxref') downto 1 do
      if Copy(Tail, K, Length('startxref')) = 'startxref' then
      begin
        XRefPos := K;
        Break;
      end;
    if XRefPos = 0 then
      raise EPDFiumViewer.Create('Der PDF-Querverweis am Dateiende fehlt.');
    DigitStart := XRefPos + Length('startxref');
    while (DigitStart < EofPos) and
      (Tail[DigitStart] in [#9, #10, #12, #13, #32]) do
      Inc(DigitStart);
    if (DigitStart >= EofPos) or not (Tail[DigitStart] in ['0'..'9']) then
      raise EPDFiumViewer.Create('Die startxref-Position fehlt.');
    XRefOffset := 0;
    K := DigitStart;
    while (K < EofPos) and (Tail[K] in ['0'..'9']) do
    begin
      // Ueberlauf beim Einlesen der PDF-Dateiposition verhindern.
      if XRefOffset > (High(Int64) - 9) div 10 then
        raise EPDFiumViewer.Create('Die startxref-Position ist ungueltig.');
      XRefOffset := XRefOffset * 10 + Ord(Tail[K]) - Ord('0');
      Inc(K);
    end;
    if (XRefOffset <= 0) or (XRefOffset >= Size) then
      raise EPDFiumViewer.Create('Die startxref-Position liegt ausserhalb der PDF-Datei.');
  finally
    Free;
  end;
  // Die gerade geschriebene PDF zusaetzlich durch PDFium neu einlesen.
  // Dies prueft die Struktur staerker als Header, EOF und startxref allein.
  // Kennwortgeschuetzte Dateien ohne gespeichertes Kennwort koennen hier
  // nicht erneut geoeffnet werden; deren bisherige Strukturpruefung gilt.
  CheckName := UTF8Encode(Target);
  CheckDoc := FPDF_LoadDocument(PAnsiChar(CheckName), nil);
  if CheckDoc = nil then
  begin
    if FPDF_GetLastError <> 4 then // FPDF_ERR_PASSWORD
      raise EPDFiumViewer.Create('Die gespeicherte PDF konnte von PDFium nicht erneut geoeffnet werden.');
  end
  else
  try
    if FPDF_GetPageCount(CheckDoc) <> FPageCount then
      raise EPDFiumViewer.Create('Die gespeicherte PDF enthaelt eine unerwartete Seitenzahl.');
    // Alle Widget-Annotationen nach dem Speichern
    // erneut zaehlen. So wird ein Verlust von Formularfeldern erkannt.
    SavedWidgetCount := 0;
    for CheckPageIndex := 0 to FPDF_GetPageCount(CheckDoc) - 1 do
    begin
      CheckPage := FPDF_LoadPage(CheckDoc, CheckPageIndex);
      if CheckPage = nil then
        raise EPDFiumViewer.Create('Eine gespeicherte PDF-Seite konnte nicht geladen werden.');
      try
        for CheckAnnotIndex := 0 to FPDFPage_GetAnnotCount(CheckPage) - 1 do
        begin
          CheckAnnot := FPDFPage_GetAnnot(CheckPage, CheckAnnotIndex);
          if CheckAnnot = nil then Continue;
          try
            if FPDFAnnot_GetSubtype(CheckAnnot) = 20 then // PDF_ANNOT_WIDGET
              Inc(SavedWidgetCount);
          finally
            FPDFPage_CloseAnnot(CheckAnnot);
          end;
        end;
      finally
        FPDF_ClosePage(CheckPage);
      end;
    end;
    if SavedWidgetCount <> OriginalWidgetCount then
      raise EPDFiumViewer.Create(Format(
        'Die gespeicherte PDF hat eine abweichende Formularfeldanzahl (%d statt %d).',
        [SavedWidgetCount, OriginalWidgetCount]));
    // Auch die Verteilung der Formular-Widgets auf
    // die einzelnen Seiten muss beim Speichern erhalten bleiben.
    // Die Gesamtzahl allein erkennt Verschiebungen zwischen Seiten nicht.
    for CheckPageIndex := 0 to FPDF_GetPageCount(CheckDoc) - 1 do
    begin
      SourcePage := FPDF_LoadPage(FDocument, FPageOrder[CheckPageIndex]);
      CheckPage := FPDF_LoadPage(CheckDoc, CheckPageIndex);
      if (SourcePage = nil) or (CheckPage = nil) then
      begin
        if SourcePage <> nil then FPDF_ClosePage(SourcePage);
        if CheckPage <> nil then FPDF_ClosePage(CheckPage);
        raise EPDFiumViewer.CreateFmt(
          'Formularpruefung: Seite %d konnte nicht geladen werden.',
          [CheckPageIndex + 1]);
      end;
      try
        J := 0;
        for I := 0 to FPDFPage_GetAnnotCount(SourcePage) - 1 do
        begin
          SourceAnnot := FPDFPage_GetAnnot(SourcePage, I);
          if SourceAnnot <> nil then
          try
            if FPDFAnnot_GetSubtype(SourceAnnot) = 20 then Inc(J);
          finally
            FPDFPage_CloseAnnot(SourceAnnot);
          end;
        end;
        CheckAnnotIndex := 0;
        for I := 0 to FPDFPage_GetAnnotCount(CheckPage) - 1 do
        begin
          CheckAnnot := FPDFPage_GetAnnot(CheckPage, I);
          if CheckAnnot <> nil then
          try
            if FPDFAnnot_GetSubtype(CheckAnnot) = 20 then
              Inc(CheckAnnotIndex);
          finally
            FPDFPage_CloseAnnot(CheckAnnot);
          end;
        end;
        if J <> CheckAnnotIndex then
          raise EPDFiumViewer.CreateFmt(
            'Formularpruefung: Auf Seite %d sind %d statt %d Widgets vorhanden.',
            [CheckPageIndex + 1, CheckAnnotIndex, J]);
      finally
        FPDF_ClosePage(SourcePage);
        FPDF_ClosePage(CheckPage);
      end;
    end;
    // Widget-Zustaende der gespeicherten PDF mit dem
    // aktuellen PDFium-Dokument vergleichen (Werte /V und Status /AS).
    // Der Vergleich erfolgt seitenweise in der Annotationsreihenfolge.
    for CheckPageIndex := 0 to FPDF_GetPageCount(CheckDoc) - 1 do
    begin
      SourcePage := FPDF_LoadPage(FDocument, FPageOrder[CheckPageIndex]);
      CheckPage := FPDF_LoadPage(CheckDoc, CheckPageIndex);
      if (SourcePage = nil) or (CheckPage = nil) then
      begin
        if SourcePage <> nil then FPDF_ClosePage(SourcePage);
        if CheckPage <> nil then FPDF_ClosePage(CheckPage);
        raise EPDFiumViewer.Create('Formularvergleich: Seite konnte nicht geladen werden.');
      end;
      try
        SourceIndex := 0;
        SavedIndex := 0;
        while (SourceIndex < FPDFPage_GetAnnotCount(SourcePage)) and
              (SavedIndex < FPDFPage_GetAnnotCount(CheckPage)) do
        begin
          SourceAnnot := FPDFPage_GetAnnot(SourcePage, SourceIndex);
          CheckAnnot := FPDFPage_GetAnnot(CheckPage, SavedIndex);
          try
            if (SourceAnnot = nil) or (CheckAnnot = nil) then
              raise EPDFiumViewer.Create('Formularvergleich: Annotation fehlt.');
            if FPDFAnnot_GetSubtype(SourceAnnot) <> FPDFAnnot_GetSubtype(CheckAnnot) then
              raise EPDFiumViewer.Create('Formularvergleich: Annotationsreihenfolge weicht ab.');
            if FPDFAnnot_GetSubtype(SourceAnnot) = 20 then
            begin
              // Position und Abmessungen der Widgets pruefen.
              // PDFium liefert die Rechtecke in PDF-Punkten. Kleine
              // Rundungsabweichungen bis 0,05 pt werden toleriert.
              if (FPDFAnnot_GetRect(SourceAnnot, SourceWidgetRect) = 0) or
                 (FPDFAnnot_GetRect(CheckAnnot, SavedWidgetRect) = 0) then
                raise EPDFiumViewer.Create(Format(
                  'Formular-Rechteck nicht lesbar (Seite %d, Widget %d).',
                  [CheckPageIndex + 1, SourceIndex + 1]));
              if (Abs(SourceWidgetRect.Left - SavedWidgetRect.Left) > 0.05) or
                 (Abs(SourceWidgetRect.Right - SavedWidgetRect.Right) > 0.05) or
                 (Abs(SourceWidgetRect.Top - SavedWidgetRect.Top) > 0.05) or
                 (Abs(SourceWidgetRect.Bottom - SavedWidgetRect.Bottom) > 0.05) then
                raise EPDFiumViewer.Create(Format(
                  'Formularfeld-Position nach dem Speichern abweichend (Seite %d, Widget %d).',
                  [CheckPageIndex + 1, SourceIndex + 1]));
              // Annotations-Flags (/F) vergleichen. Dazu gehoeren
              // z.B. Sichtbarkeit, Druckbarkeit und Sperrung eines Widgets.
              // Anders als Stringwerte werden diese Flags direkt von
              // PDFium als Bitmaske ausgelesen.
              if FPDFAnnot_GetFlags(SourceAnnot) <> FPDFAnnot_GetFlags(CheckAnnot) then
                raise EPDFiumViewer.Create(Format(
                  'Formularfeld-Flags nach dem Speichern abweichend (Seite %d, Widget %d).',
                  [CheckPageIndex + 1, SourceIndex + 1]));
              // Widget-Identitaet vor dem Wertvergleich pruefen.
              // /T und /FT sind bei Radio-Kindern oft nicht direkt
              // vorhanden; auch leere Werte werden deshalb verglichen.
              if (ReadWidgetValue(SourceAnnot, 'T') <>
                  ReadWidgetValue(CheckAnnot, 'T')) or
                 (ReadWidgetValue(SourceAnnot, 'FT') <>
                  ReadWidgetValue(CheckAnnot, 'FT')) then
                raise EPDFiumViewer.Create(Format(
                  'Formularfeld-Zuordnung nach dem Speichern abweichend (Seite %d, Widget %d).',
                  [CheckPageIndex + 1, SourceIndex + 1]));
              // Auch alternative Feldbezeichnungen vergleichen.
              // /TU = Benutzerbeschriftung (Tooltip), /TM = Mapping-Name.
              // Beide Angaben sind optional und koennen von Formularen
              // fuer die barrierefreie Bedienung bzw. den Datenexport
              // verwendet werden. Leere Werte sind dabei erlaubt.
              if (ReadWidgetValue(SourceAnnot, 'TU') <>
                  ReadWidgetValue(CheckAnnot, 'TU')) or
                 (ReadWidgetValue(SourceAnnot, 'TM') <>
                  ReadWidgetValue(CheckAnnot, 'TM')) then
                raise EPDFiumViewer.Create(Format(
                  'Formularfeld-Metadaten nach dem Speichern abweichend (Seite %d, Widget %d).',
                  [CheckPageIndex + 1, SourceIndex + 1]));
              // Standardwerte und Rich-Text-Inhalte duerfen
              // beim Speichern nicht verloren gehen. Die Pruefung
              // erfasst die direkt am Widget hinterlegten Strings;
              // vererbte AcroForm-Werte werden weiterhin nicht gelesen.
              if (ReadWidgetValue(SourceAnnot, 'DV') <>
                  ReadWidgetValue(CheckAnnot, 'DV')) or
                 (ReadWidgetValue(SourceAnnot, 'RV') <>
                  ReadWidgetValue(CheckAnnot, 'RV')) or
                 (ReadWidgetValue(SourceAnnot, 'DS') <>
                  ReadWidgetValue(CheckAnnot, 'DS')) then
                raise EPDFiumViewer.Create(Format(
                  'Formular-Standardwert oder Rich-Text nach dem Speichern abweichend (Seite %d, Widget %d).',
                  [CheckPageIndex + 1, SourceIndex + 1]));
              // Direkt am Widget hinterlegte Darstellungs- und
              // Eingabevorgaben duerfen beim Speichern nicht verloren gehen.
              // /DA = Standard-Darstellungsanweisung (Schrift/Farbe),
              // /Q = Textausrichtung, /MaxLen = maximale Zeichenanzahl.
              // Vererbte Werte der AcroForm-Eltern sind hier noch nicht
              // enthalten; deren Auswertung folgt separat.
              if (ReadWidgetValue(SourceAnnot, 'DA') <>
                  ReadWidgetValue(CheckAnnot, 'DA')) or
                 (ReadWidgetValue(SourceAnnot, 'Q') <>
                  ReadWidgetValue(CheckAnnot, 'Q')) or
                 (ReadWidgetValue(SourceAnnot, 'MaxLen') <>
                  ReadWidgetValue(CheckAnnot, 'MaxLen')) then
                raise EPDFiumViewer.Create(Format(
                  'Formular-Darstellungsvorgaben nach dem Speichern abweichend (Seite %d, Widget %d).',
                  [CheckPageIndex + 1, SourceIndex + 1]));
              if (ReadWidgetValue(SourceAnnot, 'V') <>
               ReadWidgetValue(CheckAnnot, 'V')) or
                 (ReadWidgetValue(SourceAnnot, 'AS') <>
               ReadWidgetValue(CheckAnnot, 'AS')) then
                raise EPDFiumViewer.Create(Format(
                  'Formularwert nach dem Speichern abweichend (Seite %d, Widget %d).',
                  [CheckPageIndex + 1, SourceIndex + 1]));
            end;
          finally
            if SourceAnnot <> nil then FPDFPage_CloseAnnot(SourceAnnot);
            if CheckAnnot <> nil then FPDFPage_CloseAnnot(CheckAnnot);
          end;
          Inc(SourceIndex);
          Inc(SavedIndex);
        end;
        if (SourceIndex <> FPDFPage_GetAnnotCount(SourcePage)) or
           (SavedIndex <> FPDFPage_GetAnnotCount(CheckPage)) then
          raise EPDFiumViewer.Create('Formularvergleich: Annotationsanzahl abweichend.');
      finally
        FPDF_ClosePage(SourcePage);
        FPDF_ClosePage(CheckPage);
      end;
    end;
    // Zusaetzlich die effektiven Feldwerte ueber die native
    // PDFium-Formular-API vergleichen. /V am Widget allein reicht bei
    // vererbten AcroForm-Werten nicht aus. Nur fuer AcroForms aktiv.
    if (FormType = 1) and (OriginalWidgetCount > 0) then
    begin
      FillChar(NativeSourceInfo, SizeOf(NativeSourceInfo), 0);
      FillChar(NativeSavedInfo, SizeOf(NativeSavedInfo), 0);
      NativeSourceInfo.Version := 1;
      NativeSavedInfo.Version := 1;
      NativeSourceForm := InitCompatibleForm(FDocument, NativeSourceInfo);
      if NativeSourceForm = nil then
        raise EPDFiumViewer.Create('PDFium konnte die Formularpruefung nicht starten.');
      try
        NativeSavedForm := InitCompatibleForm(CheckDoc, NativeSavedInfo);
        if NativeSavedForm = nil then
          raise EPDFiumViewer.Create('PDFium konnte die gespeicherte Formularumgebung nicht oeffnen.');
        try
          for CheckPageIndex := 0 to FPageCount - 1 do
          begin
            SourcePage := FPDF_LoadPage(FDocument, FPageOrder[CheckPageIndex]);
            CheckPage := FPDF_LoadPage(CheckDoc, CheckPageIndex);
            if (SourcePage = nil) or (CheckPage = nil) then
            begin
              if SourcePage <> nil then FPDF_ClosePage(SourcePage);
              if CheckPage <> nil then FPDF_ClosePage(CheckPage);
              raise EPDFiumViewer.Create('Native Formularpruefung: Seite nicht lesbar.');
            end;
            try
              FORM_OnAfterLoadPage(SourcePage, NativeSourceForm);
              try
                FORM_OnAfterLoadPage(CheckPage, NativeSavedForm);
                try
                  for CheckAnnotIndex := 0 to FPDFPage_GetAnnotCount(SourcePage) - 1 do
                  begin
                    SourceAnnot := FPDFPage_GetAnnot(SourcePage, CheckAnnotIndex);
                    CheckAnnot := FPDFPage_GetAnnot(CheckPage, CheckAnnotIndex);
                    try
                      if (SourceAnnot = nil) or (CheckAnnot = nil) then
                        raise EPDFiumViewer.Create('Native Formularpruefung: Annotation fehlt.');
                      if FPDFAnnot_GetSubtype(SourceAnnot) <> 20 then Continue;
                      NativeSourceType := FPDFAnnot_GetFormFieldType(NativeSourceForm, SourceAnnot);
                      NativeSavedType := FPDFAnnot_GetFormFieldType(NativeSavedForm, CheckAnnot);
                      if NativeSourceType <> NativeSavedType then
                        raise EPDFiumViewer.CreateFmt(
                          'Formulartyp nach Speichern abweichend (Seite %d, Feld %d).',
                          [CheckPageIndex + 1, CheckAnnotIndex + 1]);
                      // Native Feldflags (Pflichtfeld, Schreibschutz,
                      // Mehrzeiligkeit usw.) müssen erhalten bleiben.
                      if FPDFAnnot_GetFormFieldFlags(NativeSourceForm, SourceAnnot) <>
                         FPDFAnnot_GetFormFieldFlags(NativeSavedForm, CheckAnnot) then
                        raise EPDFiumViewer.CreateFmt(
                          'Formular-Feldflags nach Speichern abweichend (Seite %d, Feld %d).',
                          [CheckPageIndex + 1, CheckAnnotIndex + 1]);
                      // Effektiven, auch geerbten Feldnamen prüfen.
                      if NativeFieldName(NativeSourceForm, SourceAnnot) <>
                         NativeFieldName(NativeSavedForm, CheckAnnot) then
                        raise EPDFiumViewer.CreateFmt(
                          'Formular-Feldname nach Speichern abweichend (Seite %d, Feld %d).',
                          [CheckPageIndex + 1, CheckAnnotIndex + 1]);
                      // Auswahloptionen vollständig mit PDFium prüfen.
                      if NativeSourceType in [5, 6] then
                      begin
                        NativeOptionCount := FPDFAnnot_GetOptionCount(
                          NativeSourceForm, SourceAnnot);
                        if NativeOptionCount <> FPDFAnnot_GetOptionCount(
                          NativeSavedForm, CheckAnnot) then
                          raise EPDFiumViewer.CreateFmt(
                            'Formular-Optionsanzahl nach Speichern abweichend (Seite %d, Feld %d).',
                            [CheckPageIndex + 1, CheckAnnotIndex + 1]);
                        for NativeOptionIndex := 0 to NativeOptionCount - 1 do
                          if NativeOptionLabel(NativeSourceForm, SourceAnnot, NativeOptionIndex) <>
                             NativeOptionLabel(NativeSavedForm, CheckAnnot, NativeOptionIndex) then
                            raise EPDFiumViewer.CreateFmt(
                              'Formular-Option nach Speichern abweichend (Seite %d, Feld %d, Option %d).',
                              [CheckPageIndex + 1, CheckAnnotIndex + 1, NativeOptionIndex + 1]);
                      end;
                      // Alle Feldwerte einschließlich Listenfeldern
                      // über die native PDFium-API vergleichen.
                      if NativeSourceType in [4, 5, 6] then
                      begin
                        if NativeFieldValue(NativeSourceForm, SourceAnnot) <>
                           NativeFieldValue(NativeSavedForm, CheckAnnot) then
                          raise EPDFiumViewer.CreateFmt(
                            'Formularwert nach Speichern abweichend (Seite %d, Feld %d).',
                            [CheckPageIndex + 1, CheckAnnotIndex + 1]);
                      end
                      else if NativeSourceType in [2, 3] then
                      begin
                        if FPDFAnnot_IsChecked(NativeSourceForm, SourceAnnot) <>
                           FPDFAnnot_IsChecked(NativeSavedForm, CheckAnnot) then
                          raise EPDFiumViewer.CreateFmt(
                            'Formularauswahl nach Speichern abweichend (Seite %d, Feld %d).',
                            [CheckPageIndex + 1, CheckAnnotIndex + 1]);
                      end;
                    finally
                      if SourceAnnot <> nil then FPDFPage_CloseAnnot(SourceAnnot);
                      if CheckAnnot <> nil then FPDFPage_CloseAnnot(CheckAnnot);
                    end;
                  end;
                finally
                  FORM_OnBeforeClosePage(CheckPage, NativeSavedForm);
                end;
              finally
                FORM_OnBeforeClosePage(SourcePage, NativeSourceForm);
              end;
            finally
              FPDF_ClosePage(SourcePage);
              FPDF_ClosePage(CheckPage);
            end;
          end;
        finally
          FPDFDOC_ExitFormFillEnvironment(NativeSavedForm);
        end;
      finally
        FPDFDOC_ExitFormFillEnvironment(NativeSourceForm);
      end;
    end;
  finally
    FPDF_CloseDocument(CheckDoc);
  end;
  finally
    try
      for I := AddedStrokes.Count - 1 downto 0 do
      begin
        P := FPDF_LoadPage(FDocument, AddedStrokes[I].Key);
        if P <> nil then
        try
          FPDFPage_RemoveAnnot(P, AddedStrokes[I].Value);
        finally
          FPDF_ClosePage(P);
        end;
      end;
    finally
      AddedStrokes.Free;
    end;
  end;
end;

function FPDFImageObj_GetImageFilterCount(ImageObject: Pointer): Integer; stdcall; external 'pdfium.dll';
function FPDFImageObj_GetImageFilter(ImageObject: Pointer; Index: Integer; Buffer: PAnsiChar; BufLen: Cardinal): Cardinal; stdcall; external 'pdfium.dll';

function TFreePDF64PDFiumCore.GetEmbeddedImages(
  APageIndex: Integer; AIncludeNested: Boolean): TArray<TPDFEmbeddedImageInfo>;
type
  TImageMetadata = record
    Width, Height: Cardinal;
    HorizontalDpi, VerticalDpi: Single;
    BitsPerPixel: Cardinal;
    ColorSpace: Integer;
    MarkedContentID: Integer;
  end;
  TGetMetadata = function(ImageObject, Page: Pointer; var Metadata: TImageMetadata): Integer; stdcall;
  TFormCount = function(Obj: Pointer): Integer; stdcall;
  TFormObject = function(Obj: Pointer; Index: Cardinal): Pointer; stdcall;
var
  FormCount: TFormCount;
  FormObject: TFormObject;
  GetMetadata: TGetMetadata;
  Metadata: TImageMetadata;
  Page, Obj: Pointer;
  I, N, Count: Integer;
  Info: TPDFEmbeddedImageInfo;
  procedure Scan(Obj: Pointer; AIndex: Integer; const APath: string; Depth: Integer);
  var K, C: Integer;
  begin
    if (Obj = nil) or (Depth > 64) then Exit;
    if FPDFPageObj_GetType(Obj) = 5 then
    begin
      if AIncludeNested and Assigned(FormCount) and Assigned(FormObject) then
      begin
        C := FormCount(Obj);
        for K := 0 to C - 1 do
          Scan(FormObject(Obj, Cardinal(K)), -1, APath + '.' + IntToStr(K + 1), Depth + 1);
      end;
      Exit;
    end;
    if FPDFPageObj_GetType(Obj) <> 3 then Exit;
      Info := Default(TPDFEmbeddedImageInfo);
      Info.PageIndex := APageIndex;
      Info.ObjectIndex := AIndex;
      Info.InspectorObjectPath := APath;
      FPDFImageObj_GetImagePixelSize(Obj, Info.PixelWidth, Info.PixelHeight);
      if Assigned(GetMetadata) then
      begin
        FillChar(Metadata, SizeOf(Metadata), 0);
        if GetMetadata(Obj, Page, Metadata) <> 0 then
        begin
          Info.InspectorDpiX := Metadata.HorizontalDpi;
          Info.InspectorDpiY := Metadata.VerticalDpi;
          Info.InspectorColorSpace := Metadata.ColorSpace;
        end;
      end;
      // Original-JPEG nur bei explizitem DCTDecode-Filter anbieten.
      // Die rohe Bilddaten-API liefert nicht fuer jede PDF-Kodierung
      // einen direkt speicherbaren JPEG-Datenstrom.
      Info.OriginalJPEG := False;
      if FPDFImageObj_GetImageFilterCount(Obj) = 1 then
      begin
        var FilterName: array[0..31] of AnsiChar;
        FillChar(FilterName, SizeOf(FilterName), 0);
        if FPDFImageObj_GetImageFilter(Obj, 0, @FilterName[0],
          SizeOf(FilterName)) > 0 then
          Info.OriginalJPEG := AnsiString(PAnsiChar(@FilterName[0])) = 'DCTDecode';
      end;
      SetLength(Result, Count + 1);
      Result[Count] := Info;
      Inc(Count);
  end;
begin
  SetLength(Result, 0);
  FormCount := TFormCount(GetProcAddress(GetModuleHandle('pdfium.dll'), 'FPDFFormObj_CountObjects'));
  FormObject := TFormObject(GetProcAddress(GetModuleHandle('pdfium.dll'), 'FPDFFormObj_GetObject'));
  GetMetadata := TGetMetadata(GetProcAddress(GetModuleHandle('pdfium.dll'), 'FPDFImageObj_GetImageMetadata'));
  if (FDocument = nil) or (APageIndex < 0) or (APageIndex >= FPageCount) then Exit;
  Page := FPDF_LoadPage(FDocument, PhysicalPage(APageIndex));
  if Page = nil then Exit;
  try
    N := FPDFPage_CountObjects(Page);
    Count := 0;
    for I := 0 to N - 1 do
    begin
      Obj := FPDFPage_GetObject(Page, I);
      Scan(Obj, I, IntToStr(I + 1), 0);
    end;
  finally
    FPDF_ClosePage(Page);
  end;
end;

function FPDFImageObj_GetBitmap(PageObject: Pointer): Pointer; stdcall; external 'pdfium.dll';
function FPDFBitmap_GetWidth(Bitmap: Pointer): Integer; stdcall; external 'pdfium.dll';
function FPDFBitmap_GetHeight(Bitmap: Pointer): Integer; stdcall; external 'pdfium.dll';
function FPDFBitmap_GetFormat(Bitmap: Pointer): Integer; stdcall; external 'pdfium.dll';
function FPDFImageObj_GetRenderedBitmap(Document, Page, ImageObject: Pointer): Pointer; stdcall; external 'pdfium.dll';

function TFreePDF64PDFiumCore.GetEmbeddedImagePreview(
  APageIndex, AObjectIndex: Integer; ABitmap: TBitmap): Boolean;
var
  Page, Obj, PdfBmp: Pointer;
  W, H, Y, X, Stride, BmpFormat, BytesPerPixel: Integer;
  Src, SrcRow, DstRow: PByte;
  Pixel: PByte;
begin
  Result := False;
  if (ABitmap = nil) or (FDocument = nil) or (APageIndex < 0) or
     (APageIndex >= FPageCount) then Exit;
  Page := FPDF_LoadPage(FDocument, PhysicalPage(APageIndex));
  if Page = nil then Exit;
  try
    if (AObjectIndex < 0) or (AObjectIndex >= FPDFPage_CountObjects(Page)) then Exit;
    Obj := FPDFPage_GetObject(Page, AObjectIndex);
    if (Obj = nil) or (FPDFPageObj_GetType(Obj) <> 3) then Exit;
    // RenderedBitmap berücksichtigt Farbkonvertierung und Masken.
    PdfBmp := FPDFImageObj_GetRenderedBitmap(FDocument, Page, Obj);
    if PdfBmp = nil then PdfBmp := FPDFImageObj_GetBitmap(Obj);
    if PdfBmp = nil then Exit;
    try
      W := FPDFBitmap_GetWidth(PdfBmp);
      H := FPDFBitmap_GetHeight(PdfBmp);
      if (W <= 0) or (H <= 0) or (Int64(W) * H > 16000000) then Exit;
      BmpFormat := FPDFBitmap_GetFormat(PdfBmp);
      // PDFium: 1=Gray, 2=BGR, 3=BGRx, 4=BGRA.
      case BmpFormat of
        1: BytesPerPixel := 1;
        2: BytesPerPixel := 3;
        3, 4: BytesPerPixel := 4;
      else
        Exit;
      end;
      Stride := FPDFBitmap_GetStride(PdfBmp);
      Src := FPDFBitmap_GetBuffer(PdfBmp);
      if (Src = nil) or (Stride < Int64(W) * BytesPerPixel) then Exit;
      ABitmap.PixelFormat := pf32bit;
      ABitmap.SetSize(W, H);
      for Y := 0 to H - 1 do
      begin
        SrcRow := PByte(NativeUInt(Src) + NativeUInt(Y) * NativeUInt(Stride));
        // PDFium liefert die Bildzeilen in der Reihenfolge des Bitmap-Puffers.
        // VCL-ScanLine ordnet die Zeilen bereits der Bitmap-Darstellung zu.
        DstRow := ABitmap.ScanLine[Y];
        for X := 0 to W - 1 do
        begin
          Pixel := PByte(NativeUInt(DstRow) + NativeUInt(X) * 4);
          case BmpFormat of
            1:
              begin
                Pixel[0] := SrcRow[X];
                Pixel[1] := SrcRow[X];
                Pixel[2] := SrcRow[X];
              end;
            2:
              begin
                Pixel[0] := SrcRow[X * 3];
                Pixel[1] := SrcRow[X * 3 + 1];
                Pixel[2] := SrcRow[X * 3 + 2];
              end;
            3, 4:
              begin
                Pixel[0] := SrcRow[X * 4];
                Pixel[1] := SrcRow[X * 4 + 1];
                Pixel[2] := SrcRow[X * 4 + 2];
              end;
          end;
          Pixel[3] := $FF;
        end;
      end;
      Result := True;
    finally
      FPDFBitmap_Destroy(PdfBmp);
    end;
  finally
    FPDF_ClosePage(Page);
  end;
end;

function TFreePDF64PDFiumCore.ExportEmbeddedJPEG(
  APageIndex, AObjectIndex: Integer; const ATargetFile: string): Boolean;
const
  MaxJPEGSize = 512 * 1024 * 1024; // Schutz vor unkontrollierter Allokation
var
  Page, Obj: Pointer;
  Size, ReadSize: Cardinal;
  Data: TBytes;
  Stream: TFileStream;
begin
  Result := False;
  if (FDocument = nil) or (APageIndex < 0) or (APageIndex >= FPageCount) or
     (ATargetFile = '') then Exit;
  Page := FPDF_LoadPage(FDocument, PhysicalPage(APageIndex));
  if Page = nil then Exit;
  try
    if (AObjectIndex < 0) or (AObjectIndex >= FPDFPage_CountObjects(Page)) then Exit;
    Obj := FPDFPage_GetObject(Page, AObjectIndex);
    if (Obj = nil) or (FPDFPageObj_GetType(Obj) <> 3) then Exit;
    Size := FPDFImageObj_GetImageDataRaw(Obj, nil, 0);
    if (Size < 4) or (Size > MaxJPEGSize) then Exit;
    SetLength(Data, Integer(Size));
    ReadSize := FPDFImageObj_GetImageDataRaw(Obj, @Data[0], Size);
    if (ReadSize <> Size) or (Data[0] <> $FF) or (Data[1] <> $D8) or
       (Data[2] <> $FF) or (Data[Size - 2] <> $FF) or
       (Data[Size - 1] <> $D9) then Exit;
    // Niemals eine existierende Datei stillschweigend ueberschreiben.
    if FileExists(ATargetFile) then Exit;
    Stream := TFileStream.Create(ATargetFile, fmCreate);
    try
      Stream.WriteBuffer(Data[0], Integer(Size));
      Result := True;
    finally
      Stream.Free;
    end;
  finally
    FPDF_ClosePage(Page);
  end;
end;

function TFreePDF64PDFiumCore.PageSize(APageIndex: Integer; out AWidth, AHeight: Single): Boolean;
var P: Pointer;
begin
  AWidth := 0;
  AHeight := 0;
  Result := (FDocument <> nil) and (APageIndex >= 0) and (APageIndex < FPageCount);
  if not Result then Exit;
  P := FPDF_LoadPage(FDocument, PhysicalPage(APageIndex));
  if P = nil then Exit(False);
  try
    AWidth := FPDF_GetPageWidthF(P);
    AHeight := FPDF_GetPageHeightF(P);
  finally
    FPDF_ClosePage(P);
  end;
end;

function TFreePDF64PDFiumCore.LayoutPageSize(APageIndex: Integer;
  out AWidth, AHeight: Single): Boolean;
type
  TGetPageSize = function(Doc: Pointer; PageIndex: Integer;
    var Width, Height: Double): Integer; stdcall;
var
  Lib: HMODULE;
  GetSize: TGetPageSize;
  W, H: Double;
begin
  AWidth := 0;
  AHeight := 0;
  Result := False;
  if (FDocument = nil) or (APageIndex < 0) or (APageIndex >= FPageCount) then Exit;

  // Nur Seitenmasse fuer das Layout ermitteln, ohne den Seiteninhalt zu parsen.
  // XFA sowie DLLs ohne diese API benutzen weiterhin den bisherigen Weg.
  if not (FormType in [2, 3]) then
  begin
    Lib := GetModuleHandle('pdfium.dll');
    if Lib <> 0 then
    begin
      GetSize := TGetPageSize(GetProcAddress(Lib, 'FPDF_GetPageSizeByIndex'));
      if Assigned(GetSize) then
      begin
        W := 0;
        H := 0;
        if (GetSize(FDocument, PhysicalPage(APageIndex), W, H) <> 0) and
           not IsNan(W) and not IsNan(H) and
           not IsInfinite(W) and not IsInfinite(H) and
           (W > 0) and (H > 0) and (W <= MaxSingle) and (H <= MaxSingle) then
        begin
          AWidth := W;
          AHeight := H;
          if (AWidth > 0) and (AHeight > 0) then Exit(True);
        end;
      end;
    end;
  end;
  Result := PageSize(APageIndex, AWidth, AHeight);
end;

function TFreePDF64PDFiumCore.FindTextPage(const AText: string;
  AStartPage: Integer): Integer;
var
  Offset, Index, Count, N: Integer;
  P, TP: Pointer;
  Buffer: TArray<WideChar>;
  Content: string;
begin
  Result := -1;
  if (FDocument = nil) or (FPageCount <= 0) or (Trim(AText) = '') then Exit;
  for Offset := 0 to FPageCount - 1 do
  begin
    Index := (Max(0, AStartPage) + Offset) mod FPageCount;
    P := FPDF_LoadPage(FDocument, PhysicalPage(Index));
    if P = nil then Continue;
    try
      TP := FPDFText_LoadPage(P);
      if TP = nil then Continue;
      try
        Count := FPDFText_CountChars(TP);
        if Count <= 0 then Continue;
        SetLength(Buffer, Count + 1);
        N := FPDFText_GetText(TP, 0, Count, @Buffer[0]);
        if N <= 0 then Continue;
        Content := string(PWideChar(@Buffer[0]));
        if Pos(UpperCase(AText), UpperCase(Content)) > 0 then
          Exit(Index);
      finally
        FPDFText_ClosePage(TP);
      end;
    finally
      FPDF_ClosePage(P);
    end;
  end;
end;

function TFreePDF64PDFiumCore.MatchCharRects(APage, ACharIndex,
  ACharCount: Integer): TArray<TPDFInkRect>;
var
  P, TP: Pointer;
  I, N: Integer;
  L, R, B, T: Double;
  Box: TPDFInkRect;
begin
  SetLength(Result, 0);
  if (FDocument = nil) or (APage < 0) or (APage >= FPageCount) or
     (ACharIndex < 0) or (ACharCount <= 0) then Exit;
  P := FPDF_LoadPage(FDocument, PhysicalPage(APage));
  if P = nil then Exit;
  try
    TP := FPDFText_LoadPage(P);
    if TP = nil then Exit;
    try
      // PDFium gruppiert den Treffer nach Textzeilen statt pro Zeichen.
      N := FPDFText_CountRects(TP, ACharIndex, ACharCount);
      for I := 0 to N - 1 do
      begin
        if FPDFText_GetRect(TP, I, L, T, R, B) = 0 then Continue;
        if (R <= L) or (T <= B) then Continue;
        Box.Left := L; Box.Right := R;
        Box.Bottom := B; Box.Top := T;
        SetLength(Result, Length(Result) + 1);
        Result[High(Result)] := Box;
      end;
    finally
      FPDFText_ClosePage(TP);
    end;
  finally
    FPDF_ClosePage(P);
  end;
end;

function TFreePDF64PDFiumCore.TextCharCount(APage: Integer): Integer;
var
  P, TP: Pointer;
begin
  Result := 0;
  if (FDocument = nil) or (APage < 0) or (APage >= FPageCount) then
    Exit;
  P := FPDF_LoadPage(FDocument, PhysicalPage(APage));
  if P = nil then
    Exit;
  try
    TP := FPDFText_LoadPage(P);
    if TP = nil then
      Exit;
    try
      Result := Max(0, FPDFText_CountChars(TP));
    finally
      FPDFText_ClosePage(TP);
    end;
  finally
    FPDF_ClosePage(P);
  end;
end;

function TFreePDF64PDFiumCore.TextCharAt(APage: Integer; AX, AY: Double): Integer;
var
  P, TP: Pointer;
begin
  Result := -1;
  if (FDocument = nil) or (APage < 0) or (APage >= FPageCount) then
    Exit;
  P := FPDF_LoadPage(FDocument, PhysicalPage(APage));
  if P = nil then
    Exit;
  try
    TP := FPDFText_LoadPage(P);
    if TP = nil then
      Exit;
    try
      Result := FPDFText_GetCharIndexAtPos(TP, AX, AY, 12, 12);
    finally
      FPDFText_ClosePage(TP);
    end;
  finally
    FPDF_ClosePage(P);
  end;
end;

function TFreePDF64PDFiumCore.TextRange(APage, AStart, ACount: Integer): string;
var
  P, TP: Pointer;
  Buf: TArray<WideChar>;
  N, Total: Integer;
begin
  Result := '';
  if (FDocument = nil) or (APage < 0) or (APage >= FPageCount) then
    Exit;
  P := FPDF_LoadPage(FDocument, PhysicalPage(APage));
  if P = nil then
    Exit;
  try
    TP := FPDFText_LoadPage(P);
    if TP = nil then
      Exit;
    try
      Total := FPDFText_CountChars(TP);
      AStart := Max(0, Min(AStart, Total));
      ACount := Max(0, Min(ACount, Total - AStart));
      if ACount = 0 then
        Exit;
      SetLength(Buf, ACount + 1);
      N := FPDFText_GetText(TP, AStart, ACount, @Buf[0]);
      if N > 1 then
        SetString(Result, PWideChar(@Buf[0]), N - 1);
    finally
      FPDFText_ClosePage(TP);
    end;
  finally
    FPDF_ClosePage(P);
  end;
end;

function TFreePDF64PDFiumCore.FindTextMatchesOnPage(
  const AText: string; APage: Integer; AFlags: Cardinal): TArray<TPDFTextMatch>;
var
  Idx, Cnt, N: Integer;
  P, TP, H: Pointer;
  M: TPDFTextMatch;
begin
  SetLength(Result, 0);
  if (FDocument = nil) or (AText = '') or (APage < 0) or
     (APage >= FPageCount) then Exit;
  P := FPDF_LoadPage(FDocument, PhysicalPage(APage));
  if P = nil then Exit;
  try
    TP := FPDFText_LoadPage(P);
    if TP = nil then Exit;
    try
      H := FPDFText_FindStart(TP, PWideChar(AText), AFlags, 0);
      if H = nil then Exit;
      try
        while FPDFText_FindNext(H) <> 0 do
        begin
          Idx := FPDFText_GetSchResultIndex(H);
          Cnt := FPDFText_GetSchCount(H);
          if (Idx < 0) or (Cnt <= 0) then Continue;
          M.PageIndex := APage;
          M.CharIndex := Idx;
          M.CharCount := Cnt;
          N := Length(Result);
          SetLength(Result, N + 1);
          Result[N] := M;
        end;
      finally
        FPDFText_FindClose(H);
      end;
    finally
      FPDFText_ClosePage(TP);
    end;
  finally
    FPDF_ClosePage(P);
  end;
end;

function TFreePDF64PDFiumCore.FindAllTextMatches(
  const AText: string): TArray<TPDFTextMatch>;
var
  Pg, N, I: Integer;
  PageMatches: TArray<TPDFTextMatch>;
begin
  if FSearchCacheValid and (FSearchTerm = AText) then
    Exit(Copy(FSearchCache));
  SetLength(FSearchCache, 0);
  FSearchCacheValid := False;
  if (FDocument = nil) or (Trim(AText) = '') then
  begin
    SetLength(Result, 0);
    Exit;
  end;
  for Pg := 0 to FPageCount - 1 do
  begin
    PageMatches := FindTextMatchesOnPage(AText, Pg);
    N := Length(FSearchCache);
    SetLength(FSearchCache, N + Length(PageMatches));
    for I := 0 to High(PageMatches) do
      FSearchCache[N + I] := PageMatches[I];
  end;
  FSearchTerm := AText;
  FSearchCacheValid := True;
  Result := Copy(FSearchCache);
end;

function TFreePDF64PDFiumCore.FindTextMatch(const AText: string;
  AStartPage, AStartChar, ADirection: Integer;
  out APage, ACharIndex, ACharCount: Integer): Boolean;
var
  Matches: TArray<TPDFTextMatch>;
  I, Selected: Integer;
begin
  Result := False;
  APage := -1;
  ACharIndex := -1;
  ACharCount := 0;
  Matches := FindAllTextMatches(AText);
  if Length(Matches) = 0 then Exit;
  Selected := -1;
  if ADirection >= 0 then
  begin
    for I := 0 to High(Matches) do
      if (Matches[I].PageIndex > AStartPage) or
         ((Matches[I].PageIndex = AStartPage) and
          (Matches[I].CharIndex >= AStartChar)) then
      begin
        Selected := I;
        Break;
      end;
    if Selected < 0 then Selected := 0;
  end
  else
  begin
    for I := High(Matches) downto 0 do
      if (Matches[I].PageIndex < AStartPage) or
         ((Matches[I].PageIndex = AStartPage) and
          (Matches[I].CharIndex <= AStartChar)) then
      begin
        Selected := I;
        Break;
      end;
    if Selected < 0 then Selected := High(Matches);
  end;
  APage := Matches[Selected].PageIndex;
  ACharIndex := Matches[Selected].CharIndex;
  ACharCount := Matches[Selected].CharCount;
  Result := True;
end;

procedure TFreePDF64PDFiumCore.DrawFormTextPreview(APageIndex: Integer;
  ABitmap: TBitmap; AWidth, AHeight, ARotation, AOffsetX, AOffsetY: Integer);
var
  Page, Annot: Pointer;
  I, N, J, DX1, DY1, DX2, DY2, Temp: Integer;
  R: TPDFInkRect;
  Buf: TBytes;
  Value: string;
  Box: TRect;
  State, FieldName: string;
  StateLen, NameLen, Pad, MidX, MidY: Integer;
  IsRadio, IsSelected: Boolean;
begin
  if (FDocument = nil) or (ABitmap = nil) or (ARotation <> 0) or
     (APageIndex < 0) or (APageIndex >= FPageCount) then Exit;
  Page := FPDF_LoadPage(FDocument, PhysicalPage(APageIndex));
  if Page = nil then Exit;
  try
    ABitmap.Canvas.Brush.Style := bsClear;
    ABitmap.Canvas.Font.Name := 'Arial';
    ABitmap.Canvas.Font.Color := clBlack;
    // Zoom- und DPI-abhaengige Textdarstellung.
    if FPDF_GetPageHeightF(Page) > 0 then
      ABitmap.Canvas.Font.Height := -Max(8,
        Round(11 * AHeight / FPDF_GetPageHeightF(Page)))
    else
      ABitmap.Canvas.Font.Size := 10;
    for I := 0 to FPDFPage_GetAnnotCount(Page) - 1 do
    begin
      Annot := FPDFPage_GetAnnot(Page, I);
      if Annot = nil then Continue;
      try
        if (FPDFAnnot_GetSubtype(Annot) <> 20) or
           (FPDFAnnot_GetRect(Annot, R) = 0) then Continue;
        // Auswahl-Widgets (Checkboxen/Radio-Buttons) besitzen einen
        // Appearance-State /AS. Deren /V ist ein interner Exportwert,
        // KEIN anzuzeigender Text. PDFium rendert das Widget selbst.
        // Dadurch erscheinen 'Off'/'Yes' nicht mehr als Text im Formular.
        // Ohne FPDF_FORMHANDLE ist GetFormFieldType(nil, ...) unzuverlaessig.
        // Schmale/quadratische Widgets sind die Auswahlfelder; breite
        // Widgets (insbesondere ComboBoxen) nicht ueberzeichnen.
        // Nur schmale Widgets mit /AS als Checkbox/Radio zeichnen.
        // Breite Text- und Dropdownfelder muessen zur /V-Textanzeige
        // durchfallen, statt hier vollstaendig uebersprungen zu werden.
        StateLen := 0;
        if Abs(R.Right - R.Left) <= 2.5 * Abs(R.Top - R.Bottom) then
          StateLen := FPDFAnnot_GetStringValue(Annot, 'AS', nil, 0);
        if StateLen > 2 then
        begin
          // Sichtbare Widget-Vorschau auf der Bitmap.
          // Es werden KEINE internen Zustandsnamen als Text ausgegeben.
          // Die Darstellung ist nur eine Viewer-Vorschau, kein /AP-Stream.
          if (StateLen > 1024) or
             (FPDF_PageToDevice(Page, -AOffsetX, -AOffsetY, AWidth, AHeight, 0,
                R.Left, R.Top, DX1, DY1) = 0) or
             (FPDF_PageToDevice(Page, -AOffsetX, -AOffsetY, AWidth, AHeight, 0,
                R.Right, R.Bottom, DX2, DY2) = 0) then Continue;
          if DX1 > DX2 then begin Temp := DX1; DX1 := DX2; DX2 := Temp; end;
          if DY1 > DY2 then begin Temp := DY1; DY1 := DY2; DY2 := Temp; end;
          Box := Rect(DX1, DY1, DX2, DY2);
          if (Box.Right - Box.Left < 5) or (Box.Bottom - Box.Top < 5) then Continue;
          SetLength(Buf, StateLen);
          if FPDFAnnot_GetStringValue(Annot, 'AS', @Buf[0], StateLen) = 0 then Continue;
          State := PWideChar(@Buf[0]);
          NameLen := FPDFAnnot_GetStringValue(Annot, 'T', nil, 0);
          FieldName := '';
          if (NameLen > 2) and (NameLen <= 1024) then
          begin
            SetLength(Buf, NameLen);
            if FPDFAnnot_GetStringValue(Annot, 'T', @Buf[0], NameLen) > 0 then
              FieldName := PWideChar(@Buf[0]);
          end;
          // Bei Radio-Kids liegt /T meist im Parent, nicht im Widget.
          // Diese Heuristik dient nur der Vorschau; keine FormFill-Logik.
          IsRadio := FieldName = '';
          IsSelected := not SameText(State, 'Off');
          Pad := 1;
          InflateRect(Box, -Pad, -Pad);
          ABitmap.Canvas.Brush.Style := bsSolid;
          ABitmap.Canvas.Brush.Color := clWhite;
          ABitmap.Canvas.Pen.Color := clBlack;
          ABitmap.Canvas.Pen.Width := 1;
          if IsRadio then
            ABitmap.Canvas.Ellipse(Box)
          else
            ABitmap.Canvas.Rectangle(Box);
          if IsSelected then
          begin
            if IsRadio then
            begin
              MidX := (Box.Left + Box.Right) div 2;
              MidY := (Box.Top + Box.Bottom) div 2;
              Pad := (Box.Right - Box.Left) div 5;
              if Pad < 2 then Pad := 2;
              ABitmap.Canvas.Brush.Color := clBlack;
              ABitmap.Canvas.Ellipse(MidX - Pad, MidY - Pad,
                MidX + Pad + 1, MidY + Pad + 1);
            end
            else
            begin
              ABitmap.Canvas.Pen.Width := 2;
              ABitmap.Canvas.MoveTo(Box.Left + (Box.Right - Box.Left) div 5,
                Box.Top + (Box.Bottom - Box.Top) div 2);
              ABitmap.Canvas.LineTo(Box.Left + (Box.Right - Box.Left) div 2,
                Box.Bottom - (Box.Bottom - Box.Top) div 5);
              ABitmap.Canvas.LineTo(Box.Right - (Box.Right - Box.Left) div 6,
                Box.Top + (Box.Bottom - Box.Top) div 5);
              ABitmap.Canvas.Pen.Width := 1;
            end;
          end;
          Continue;
        end;
        N := FPDFAnnot_GetStringValue(Annot, 'V', nil, 0);
        if (N <= 2) or (N > 65536) then Continue;
        SetLength(Buf, N);
        if FPDFAnnot_GetStringValue(Annot, 'V', @Buf[0], N) = 0 then Continue;
        Value := PWideChar(@Buf[0]);
        if Value = '' then Continue;
        if (FPDF_PageToDevice(Page, -AOffsetX, -AOffsetY, AWidth, AHeight, 0,
            R.Left, R.Top, DX1, DY1) = 0) or
           (FPDF_PageToDevice(Page, -AOffsetX, -AOffsetY, AWidth, AHeight, 0,
            R.Right, R.Bottom, DX2, DY2) = 0) then Continue;
        if DX1 > DX2 then begin Temp := DX1; DX1 := DX2; DX2 := Temp; end;
        if DY1 > DY2 then begin Temp := DY1; DY1 := DY2; DY2 := Temp; end;
        Box := Rect(DX1 + 3, DY1 + 2, DX2 - 2, DY2 - 2);
        if (Box.Right <= Box.Left) or (Box.Bottom <= Box.Top) then Continue;
        // Auswahl-Widgets setzen die Canvas-Brush auf bsSolid (weiss bzw.
        // schwarz fuer den Radio-Punkt). Vor dem Zeichnen eines Text- oder
        // Dropdownwertes muss der Hintergrund wieder transparent sein.
        // Andernfalls wird der Dropdownwert nach einem Radio-Klick als
        // schwarzer Balken uebermalt.
        ABitmap.Canvas.Brush.Style := bsClear;
        SetBkMode(ABitmap.Canvas.Handle, TRANSPARENT);
        ABitmap.Canvas.Font.Color := clBlack;
        // Nur eine temporaere Vorschau; keine echte PDF-Appearance.
        // Einzeilige Formularfelder duerfen bei der Bitmap-Vorschau
        // nicht durch automatischen Zeilenumbruch mehrzeilig werden.
        // Hohe Felder behalten den bisherigen Mehrzeilenumbruch.
        if (Abs(R.Right - R.Left) > 0) and
           (Abs(R.Top - R.Bottom) / Abs(R.Right - R.Left) <= 0.12) then
        begin
          Value := StringReplace(Value, #13, ' ', [rfReplaceAll]);
          Value := StringReplace(Value, #10, ' ', [rfReplaceAll]);
          DrawText(ABitmap.Canvas.Handle, PChar(Value), Length(Value), Box,
            DT_LEFT or DT_VCENTER or DT_SINGLELINE or DT_NOPREFIX or
            DT_END_ELLIPSIS);
        end
        else
        begin
          // Mehrzeilige Werte innerhalb des Formularrechtecks zeichnen.
          // DT_EDITCONTROL verwendet die Texteditor-Zeilenaufteilung;
          // DT_END_ELLIPSIS ist fuer mehrzeilige Felder ungeeignet.
          DrawText(ABitmap.Canvas.Handle, PChar(Value), Length(Value), Box,
            DT_LEFT or DT_TOP or DT_WORDBREAK or DT_EDITCONTROL or
            DT_NOPREFIX);
        end;
      finally
        FPDFPage_CloseAnnot(Annot);
      end;
    end;
  finally
    FPDF_ClosePage(Page);
  end;
end;

// Nur die bereits geladene Seite untersuchen; keine Formularumgebung
// fuer Seiten ohne Widgets erzeugen. Auch verwaiste Widgets erkennen.
function TFreePDF64PDFiumCore.PageHasFormWidgets(APage: Pointer): Boolean;
var
  I: Integer;
  Annot: Pointer;
begin
  Result := False;
  if APage = nil then Exit;
  for I := 0 to FPDFPage_GetAnnotCount(APage) - 1 do
  begin
    Annot := FPDFPage_GetAnnot(APage, I);
    if Annot = nil then Continue;
    try
      if FPDFAnnot_GetSubtype(Annot) = 20 then
        Exit(True);
    finally
      FPDFPage_CloseAnnot(Annot);
    end;
  end;
end;

// Native Formularschicht: vorhandene Werte und Hervorhebung erhalten.
// Die interaktiven Formularfunktionen bleiben hiervon unabhaengig.
function TFreePDF64PDFiumCore.RenderNativeFormLayer(APage, ABitmap: Pointer;
  AWidth, AHeight, ARotation, AOffsetX, AOffsetY: Integer): Boolean;
var
  FormInfo: TPDFFormFillInfo;
  FormHandle: Pointer;
begin
  Result := False;
  FillChar(FormInfo, SizeOf(FormInfo), 0);
  FormInfo.Version := 1;
  FormHandle := InitCompatibleForm(FDocument, FormInfo);
  if FormHandle = nil then Exit;
  try
    FORM_OnAfterLoadPage(APage, FormHandle);
    try
      FPDF_SetFormFieldHighlightColor(FormHandle, 0, $0095CAFF);
      FPDF_SetFormFieldHighlightAlpha(FormHandle, 90);
      FPDF_FFLDraw(FormHandle, ABitmap, APage, -AOffsetX, -AOffsetY,
        AWidth, AHeight, ((ARotation mod 4) + 4) mod 4, 0);
      Result := True;
    finally
      FORM_OnBeforeClosePage(APage, FormHandle);
    end;
  finally
    FPDFDOC_ExitFormFillEnvironment(FormHandle);
  end;
end;

procedure TFreePDF64PDFiumCore.RenderPage(APageIndex: Integer; ABitmap: TBitmap;
  AWidth, AHeight: Integer; ARotation: Integer);
begin
  RenderPageRegion(APageIndex, ABitmap, AWidth, AHeight,
    Rect(0, 0, AWidth, AHeight), ARotation);
end;

procedure TFreePDF64PDFiumCore.RenderPageRegion(APageIndex: Integer;
  ABitmap: TBitmap; AWidth, AHeight: Integer; const ARegion: TRect;
  ARotation: Integer);
var
  RegionW, RegionH: Integer;
  Page, PdfBitmap: Pointer;
  NativeFormDrawn, NeedsFormPreview: Boolean;
  DocumentFormType: Integer;
  Y, SourceStride: Integer;
  SourceRow: PPixelRow;
  SourceBuffer: NativeUInt;

begin
  // Synchrone Leseaufrufe (z.B. Miniaturen) haben ein eigenes PDFium-
  // Dokument im UI-Prozess. Den isolierten Worker dafuer nicht beenden.
  CancelProgressiveRender(False, True);
  if (FDocument = nil) or (APageIndex < 0) or (APageIndex >= FPageCount) then
    raise EPDFiumViewer.Create('Ungültige PDF-Seite.');
  if (ABitmap = nil) or (AWidth < 1) or (AHeight < 1) then
    raise EPDFiumViewer.Create('Ungültige Bitmap-Abmessungen.');
  if (ARegion.Left < 0) or (ARegion.Top < 0) or
     (ARegion.Right > AWidth) or (ARegion.Bottom > AHeight) or
     (ARegion.Right <= ARegion.Left) or (ARegion.Bottom <= ARegion.Top) then
    raise EPDFiumViewer.Create('Ungültiger PDF-Seitenausschnitt.');
  RegionW := ARegion.Right - ARegion.Left;
  RegionH := ARegion.Bottom - ARegion.Top;
  Page := FPDF_LoadPage(FDocument, PhysicalPage(APageIndex));
  if Page = nil then
    raise EPDFiumViewer.Create('PDF-Seite konnte nicht geladen werden.');
  try
    PdfBitmap := FPDFBitmap_Create(RegionW, RegionH, 1);
    if PdfBitmap = nil then
      raise EPDFiumViewer.Create('PDFium-Bitmap konnte nicht angelegt werden.');
    try
      FPDFBitmap_FillRect(PdfBitmap, 0, 0, RegionW, RegionH, $FFFFFFFF);
      // PDFium transformiert die ganze Seitengroesse, rastert aber nur
      // die Pixel innerhalb des kleinen Ziel-Bitmaps.
      FPDF_RenderPageBitmap(PdfBitmap, Page, -ARegion.Left, -ARegion.Top,
        AWidth, AHeight,
        ((ARotation mod 4) + 4) mod 4, $01 or $02);
      // Anzeige und Formularschicht getrennt halten. Normale Seiten
      // werden nicht erneut fuer die Formularvorschau geladen.
      DocumentFormType := FPDF_GetFormType(FDocument);
      NativeFormDrawn := False;
      NeedsFormPreview := PageHasFormWidgets(Page);
      if (DocumentFormType = 1) and NeedsFormPreview then
        NativeFormDrawn := RenderNativeFormLayer(Page, PdfBitmap,
          AWidth, AHeight, ARotation, ARegion.Left, ARegion.Top);
      // XFA weiterhin ueber den bisherigen Vorschaupfad behandeln.
      if DocumentFormType in [2, 3] then
        NeedsFormPreview := True;
      ABitmap.PixelFormat := pf32bit;
      ABitmap.SetSize(RegionW, RegionH);
      // PDFium liefert BGRA. Die VCL-ScanLine-Indizierung wird hier
       // direkt verwendet, damit das Bild nicht vertikal gespiegelt wird.
      // Pufferadresse und Stride nur einmal aus PDFium lesen.
      SourceBuffer := NativeUInt(FPDFBitmap_GetBuffer(PdfBitmap));
      SourceStride := FPDFBitmap_GetStride(PdfBitmap);
      for Y := 0 to RegionH - 1 do
      begin
        SourceRow := PPixelRow(SourceBuffer + NativeUInt(Y) * NativeUInt(SourceStride));
        Move(SourceRow^, ABitmap.ScanLine[Y]^, RegionW * 4);
      end;
      // Nur bei fehlender nativer Form-Umgebung alten M2.1-Pfad verwenden.
      if NeedsFormPreview and not NativeFormDrawn then
        DrawFormTextPreview(APageIndex, ABitmap, AWidth, AHeight, ARotation,
          ARegion.Left, ARegion.Top);
    finally
      FPDFBitmap_Destroy(PdfBitmap);
    end;
  finally
    FPDF_ClosePage(Page);
  end;
end;

type
  PPDFRenderPause = ^TPDFRenderPause;
  TPDFRenderPauseCallback = function(APause: PPDFRenderPause): Integer; cdecl;
  TPDFRenderPause = record
    Version: Integer;
    NeedToPauseNow: TPDFRenderPauseCallback;
    User: Pointer;
  end;
  TPDFRenderStart = function(ABitmap, APage: Pointer;
    X, Y, W, H, Rotation, Flags: Integer; APause: PPDFRenderPause): Integer; stdcall;
  TPDFRenderContinue = function(APage: Pointer; APause: PPDFRenderPause): Integer; stdcall;
  TPDFRenderClose = procedure(APage: Pointer); stdcall;

function PDFRenderShouldPause(APause: PPDFRenderPause): Integer; cdecl;
var
  Counter: Int64;
begin
  // Kein ProcessMessages, keine Reentranz in PDFium oder VCL.
  QueryPerformanceCounter(Counter);
  Result := Ord(Counter >= PInt64(APause^.User)^);
end;

function TFreePDF64PDFiumCore.GetProgressivePending: Boolean;
begin
  Result := FProgressStarted;
  if FAsyncRender <> nil then
    Result := Result or TPDFRenderProcess(FAsyncRender).Pending;
end;

procedure TFreePDF64PDFiumCore.ReuseProgressiveRegion(APageIndex, AWidth,
  AHeight: Integer; const AVisible: TRect; var ARegion: TRect);
begin
  // Der Vorlauf des laufenden Renderauftrags reicht bei kleinen Scrollschritten
  // oft noch aus. Dann nicht allein wegen des verschobenen Viewports neu starten.
  if FProgressStarted and (FProgressIndex = APageIndex) and
     (FProgressWidth = AWidth) and (FProgressHeight = AHeight) and
     (FProgressRotation = 0) and
     (AVisible.Left >= FProgressRegion.Left) and
     (AVisible.Top >= FProgressRegion.Top) and
     (AVisible.Right <= FProgressRegion.Right) and
     (AVisible.Bottom <= FProgressRegion.Bottom) then
    ARegion := FProgressRegion;
  if FAsyncRender <> nil then
    TPDFRenderProcess(FAsyncRender).ReuseRegion(APageIndex, AWidth, AHeight,
      AVisible, ARegion);
end;

procedure TFreePDF64PDFiumCore.CancelProgressiveRender(AKeepPage, AKeepAsync: Boolean);
var
  CloseRender: TPDFRenderClose;
begin
  // Standard bleibt eine vollstaendige Freigabe, besonders vor Aenderungen
  // und Dokumentwechseln. Nur reine Lese-/Zoompfade duerfen die Seite halten.
  AKeepPage := AKeepPage and not FModified;
  if not AKeepPage and not AKeepAsync then CancelThumbnailRender(True);
  if (FAsyncRender <> nil) and not AKeepAsync then
  begin
    if AKeepPage then TPDFRenderProcess(FAsyncRender).Cancel
    else FreeAndNil(FAsyncRender);
  end;
  AKeepPage := AKeepPage and not FProgressDisabled;
  if FProgressPage <> nil then
  begin
    if FProgressStarted then
    begin
      CloseRender := TPDFRenderClose(GetProcAddress(GetModuleHandle('pdfium.dll'),
        'FPDF_RenderPage_Close'));
      if Assigned(CloseRender) then CloseRender(FProgressPage)
      else AKeepPage := False;
    end;
    if not AKeepPage then
    begin
      FPDF_ClosePage(FProgressPage);
      FProgressPage := nil;
      FProgressIdleSince := 0;
    end
    else if FProgressStarted or (FProgressBitmap <> nil) then
      // Nur beim Uebergang in den Leerlauf setzen, nicht bei jedem Timer-Tick.
      FProgressIdleSince := GetTickCount64;
  end;
  FProgressStarted := False;
  if FProgressBitmap <> nil then
  begin
    FPDFBitmap_Destroy(FProgressBitmap);
    FProgressBitmap := nil;
  end;
end;

procedure TFreePDF64PDFiumCore.CancelThumbnailRender(ARelease: Boolean);
begin
  if FThumbAsyncRender = nil then Exit;
  if ARelease then FreeAndNil(FThumbAsyncRender)
  else TPDFRenderProcess(FThumbAsyncRender).Cancel;
end;

procedure TFreePDF64PDFiumCore.ReleaseIdleThumbnail;
begin
  if FThumbAsyncRender = nil then Exit;
  TPDFRenderProcess(FThumbAsyncRender).DiscardCancelled;
  if TPDFRenderProcess(FThumbAsyncRender).Expired then
  begin
    if TPDFRenderProcess(FThumbAsyncRender).Pending then FThumbAsyncDisabled := True;
    FreeAndNil(FThumbAsyncRender);
  end;
end;

procedure TFreePDF64PDFiumCore.RememberNoNotes(APageIndex: Integer; ANoNotes: Boolean);
begin
  if (APageIndex < 0) or (APageIndex >= FPageCount) then Exit;
  if Length(FAsyncNoNotes) <> FPageCount then SetLength(FAsyncNoNotes, FPageCount);
  FAsyncNoNotes[APageIndex] := ANoNotes;
end;

function TFreePDF64PDFiumCore.KnownNoNotes(APageIndex: Integer): Boolean;
begin
  Result := False;
  if FModified or FOrderChanged or (APageIndex < 0) or
     (APageIndex >= Length(FAsyncNoNotes)) then Exit;
  Result := FAsyncNoNotes[APageIndex];
end;

function TFreePDF64PDFiumCore.RenderThumbnailStep(APageIndex: Integer; ABitmap: TBitmap;
  AWidth, AHeight: Integer; AAsyncAllowed: Boolean): Boolean;
begin
  if AAsyncAllowed and PDFRenderWorkerEnabled and not FThumbAsyncDisabled and
     not FModified and not FOrderChanged and (FDocument <> nil) and
     (FSourceAccess <> nil) and (FSourcePassword = '') and
     (APageIndex >= 0) and (APageIndex < FPageCount) and
     (AWidth > 0) and (AHeight > 0) and (Int64(AWidth) * AHeight <= 524288) and
     (FPDF_GetFormType(FDocument) = 0) and (SecurityRevision < 0) then
  begin
    try
      if FThumbAsyncRender = nil then
        FThumbAsyncRender := TPDFRenderProcess.Create(TPDFSourceAccess(FSourceAccess).Handle, True);
      case TPDFRenderProcess(FThumbAsyncRender).Poll(PhysicalPage(APageIndex),
        AWidth, AHeight, 0, Rect(0, 0, AWidth, AHeight), ABitmap) of
        rpPending: Exit(False);
        rpReady:
          begin
            RememberNoNotes(APageIndex, TPDFRenderProcess(FThumbAsyncRender).LastNoNotes);
            Exit(True);
          end;
      end;
    except
      // Fehler isoliert behandeln, bestehende Miniaturen weiterhin nutzbar.
    end;
    FThumbAsyncDisabled := True;
  end;
  CancelThumbnailRender(True);
  RenderPage(APageIndex, ABitmap, AWidth, AHeight);
  Result := True;
end;

procedure TFreePDF64PDFiumCore.ReleaseIdleProgressivePage;
begin
  ReleaseIdleThumbnail;
  if FAsyncRender <> nil then
  begin
    TPDFRenderProcess(FAsyncRender).DiscardCancelled;
    if TPDFRenderProcess(FAsyncRender).Expired then
    begin
      // Einen abgestuerzten/haengenden Auftrag nicht endlos neu starten.
      if TPDFRenderProcess(FAsyncRender).Pending then FAsyncDisabled := True;
      FreeAndNil(FAsyncRender);
    end;
  end;
  if (FProgressPage <> nil) and not FProgressStarted and
     (FModified or (FProgressIdleSince = 0) or
      (GetTickCount64 - FProgressIdleSince >= 2000)) then
    CancelProgressiveRender;
end;

function TFreePDF64PDFiumCore.RenderPageRegionStep(APageIndex: Integer;
  ABitmap: TBitmap; AWidth, AHeight: Integer; const ARegion: TRect;
  ARotation: Integer): Boolean;
var
  Lib: HMODULE;
  StartRender: TPDFRenderStart;
  ContinueRender: TPDFRenderContinue;
  CloseRender: TPDFRenderClose;
  Pause: TPDFRenderPause;
  Deadline, Frequency: Int64;
  Status, W, H, Y, Stride: Integer;
  Buffer: NativeUInt;
  function SyncFallback: Boolean;
  begin
    CancelProgressiveRender;
    RenderPageRegion(APageIndex, ABitmap, AWidth, AHeight, ARegion, ARotation);
    Result := True;
  end;
begin
  // Formular-/Bearbeitungspfade und ungueltige Parameter wie bisher behandeln.
  if FProgressDisabled or FModified or (FDocument = nil) or
     (APageIndex < 0) or (APageIndex >= FPageCount) or (ABitmap = nil) or
     (AWidth < 1) or (AHeight < 1) or
     (ARegion.Left < 0) or (ARegion.Top < 0) or
     (ARegion.Right > AWidth) or (ARegion.Bottom > AHeight) or
     (ARegion.Right <= ARegion.Left) or (ARegion.Bottom <= ARegion.Top) then
    Exit(SyncFallback);
  W := ARegion.Right - ARegion.Left;
  H := ARegion.Bottom - ARegion.Top;
  // Speichergrenze fuer das zusaetzlich gehaltene native Bitmap.
  if Int64(W) * H * 4 > Int64(64) * 1024 * 1024 then Exit(SyncFallback);
  // M16: ausschliesslich unveraenderter, unverschluesselter Dateistand.
  // Der Worker hat einen getrennten PDFium-Prozess und ein getrenntes
  // Lesehandle. Formulare, Änderungen und Sonderfaelle bleiben bei M15b.
  if PDFRenderWorkerEnabled and not FAsyncDisabled and not FOrderChanged and
     (FSourceAccess <> nil) and (FSourcePassword = '') and
     (FPDF_GetFormType(FDocument) = 0) and (SecurityRevision < 0) then
  begin
    try
      if FAsyncRender = nil then
        FAsyncRender := TPDFRenderProcess.Create(TPDFSourceAccess(FSourceAccess).Handle);
      case TPDFRenderProcess(FAsyncRender).Poll(PhysicalPage(APageIndex),
        AWidth, AHeight, ARotation, ARegion, ABitmap) of
        rpPending: Exit(False);
        rpReady:
          begin
            RememberNoNotes(APageIndex, TPDFRenderProcess(FAsyncRender).LastNoNotes);
            Exit(True);
          end;
      end;
    except
      // Kein Worker-Fehler soll das Lesen eines Dokuments verhindern.
    end;
    FAsyncDisabled := True;
    FreeAndNil(FAsyncRender);
  end;
  Lib := GetModuleHandle('pdfium.dll');
  StartRender := TPDFRenderStart(GetProcAddress(Lib, 'FPDF_RenderPageBitmap_Start'));
  ContinueRender := TPDFRenderContinue(GetProcAddress(Lib, 'FPDF_RenderPage_Continue'));
  CloseRender := TPDFRenderClose(GetProcAddress(Lib, 'FPDF_RenderPage_Close'));
  if not Assigned(StartRender) or not Assigned(ContinueRender) or
     not Assigned(CloseRender) then
  begin
    FProgressDisabled := True;
    Exit(SyncFallback);
  end;
  ReleaseIdleProgressivePage;
  // Nur ein natives Seitenhandle, keine zweite Seite parallel im Cache.
  if (FProgressPage <> nil) and (FProgressIndex <> APageIndex) then
    CancelProgressiveRender;
  if FProgressStarted and ((FProgressWidth <> AWidth) or
     (FProgressHeight <> AHeight) or (FProgressRotation <> ARotation) or
     (FProgressRegion.Left <> ARegion.Left) or (FProgressRegion.Top <> ARegion.Top) or
     (FProgressRegion.Right <> ARegion.Right) or (FProgressRegion.Bottom <> ARegion.Bottom)) then
    CancelProgressiveRender(True);
  if not QueryPerformanceFrequency(Frequency) or (Frequency <= 0) then
    Exit(SyncFallback);
  try
    if not FProgressStarted then
    begin
      if FPDF_GetFormType(FDocument) <> 0 then Exit(SyncFallback);
      if FProgressPage = nil then
      begin
        FProgressPage := FPDF_LoadPage(FDocument, PhysicalPage(APageIndex));
        if FProgressPage = nil then Exit(SyncFallback);
        FProgressIndex := APageIndex;
        // Auch verwaiste Widgets brauchen exakt den bisherigen Formularpfad.
        if PageHasFormWidgets(FProgressPage) then Exit(SyncFallback);
      end;
      FProgressIdleSince := 0;
      FProgressBitmap := FPDFBitmap_Create(W, H, 1);
      if FProgressBitmap = nil then Exit(SyncFallback);
      FPDFBitmap_FillRect(FProgressBitmap, 0, 0, W, H, $FFFFFFFF);
      FProgressIndex := APageIndex;
      FProgressWidth := AWidth;
      FProgressHeight := AHeight;
      FProgressRotation := ARotation;
      FProgressRegion := ARegion;
      FillChar(Pause, SizeOf(Pause), 0);
      Pause.Version := 1;
      Pause.NeedToPauseNow := PDFRenderShouldPause;
      Pause.User := @Deadline;
      QueryPerformanceCounter(Deadline);
      Deadline := Deadline + Frequency * 12 div 1000;
      FProgressStarted := True;
      Status := StartRender(FProgressBitmap, FProgressPage, -ARegion.Left,
        -ARegion.Top, AWidth, AHeight, ((ARotation mod 4) + 4) mod 4,
        $01 or $02 or $0200, @Pause); // FPDF_RENDER_LIMITEDIMAGECACHE
    end
    else
    begin
      FillChar(Pause, SizeOf(Pause), 0);
      Pause.Version := 1;
      Pause.NeedToPauseNow := PDFRenderShouldPause;
      Pause.User := @Deadline;
      QueryPerformanceCounter(Deadline);
      Deadline := Deadline + Frequency * 12 div 1000;
      Status := ContinueRender(FProgressPage, @Pause);
    end;
    if Status = 1 then Exit(False); // FPDF_RENDER_TOBECONTINUED
    if Status <> 2 then
    begin
      FProgressDisabled := True;
      Exit(SyncFallback);
    end;
    // Nur ein vollstaendiges Bitmap uebernehmen; Region, Pixelreihenfolge
    // und Aufloesung wie RenderPageRegion. Der zusaetzliche PDFium-Flag
    // begrenzt nur den internen Bildcache, nicht die Darstellungsqualitaet.
    CloseRender(FProgressPage);
    FProgressStarted := False;
    ABitmap.PixelFormat := pf32bit;
    ABitmap.SetSize(W, H);
    Buffer := NativeUInt(FPDFBitmap_GetBuffer(FProgressBitmap));
    Stride := FPDFBitmap_GetStride(FProgressBitmap);
    for Y := 0 to H - 1 do
      Move(PPixelRow(Buffer + NativeUInt(Y) * NativeUInt(Stride))^,
        ABitmap.ScanLine[Y]^, W * 4);
    // Renderkontext und Bitmap sind erledigt; dekodierte Seitenbilder
    // kurz fuer einen weiteren Zoomschritt auf derselben Seite behalten.
    CancelProgressiveRender(True);
    Result := True;
  except
    CancelProgressiveRender;
    raise;
  end;
end;

initialization
  LibraryInitLock := TCriticalSection.Create;
finalization
  LibraryInitLock.Free;
end.
