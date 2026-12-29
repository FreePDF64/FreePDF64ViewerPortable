unit uFreePDFVCLRibbon33e;

interface

uses
  System.Generics.Collections, System.SysUtils, System.Classes, System.Types, System.Math,
  Vcl.Controls, Vcl.ExtCtrls, Vcl.StdCtrls, Vcl.Buttons,
  Vcl.Graphics, Vcl.ImgList, Vcl.VirtualImageList, Vcl.Menus, Vcl.Dialogs, Winapi.Windows, Winapi.Messages, uPDFLanguage;

type
  TVCLRibbonCommandEvent = procedure(Sender: TObject; CommandId: Integer;
    const Value: string) of object;

  // Symbol auch bei deaktivierten Befehlen selbst zeichnen. Die
  // VCL-Darstellung deaktivierter TSpeedButton-Symbole wird nicht verwendet.
  TRibbonSpeedButton = class(TSpeedButton)
  private
    FIcon: Vcl.Graphics.TBitmap;
    FOrangeActive: Boolean;
    FUnitSelected: Boolean;
  protected
    procedure Paint; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure SetRibbonIcon(const AFileName: string);
    procedure SetViewModeIcon(AMode: Integer; AColor: TColor);
    procedure SetOrangeActive(Value: Boolean);
    procedure SetUnitSelected(Value: Boolean);
  end;

  // DPI- und designgerechte Einklappschaltfläche ohne externe Symbole.
  TRibbonCollapseButton = class(TGraphicControl)
  private
    FExpanded: Boolean;
    FHovered: Boolean;
    FTextColor: TColor;
    FSurfaceColor: TColor;
    procedure CMMouseEnter(var Message: TMessage); message CM_MOUSEENTER;
    procedure CMMouseLeave(var Message: TMessage); message CM_MOUSELEAVE;
  protected
    procedure Paint; override;
  public
    constructor Create(AOwner: TComponent); override;
    procedure SetExpanded(Value: Boolean);
    procedure SetPalette(ATextColor, ASurfaceColor: TColor);
  end;

  TFreePDFVCLRibbon = class(TPanel)
  private
    FTabs: TPanel;
    FContent: TPanel;
    FPages: TList;
    FTabPanels: TList;
    FActiveTab: Integer;
    FShowImageTools: Boolean;
    FShowPDFTools: Boolean;
    FUpdatingCombos: Boolean;
    FOnCommand: TVCLRibbonCommandEvent;
    FThemeBackground, FThemeText, FThemeAccent: TColor;
    FIconImages: TVirtualImageList;
    FCollapseButton: TRibbonCollapseButton;
    FBottomDivider: TBevel;
    FCollapsed: Boolean;
    FOnCollapseChanged: TNotifyEvent;
    FOnCollapseChanging, FOnCollapseFinished: TNotifyEvent;
    FTabPreviewCheck: TCheckBox;
    FUpdateAutoCheck: TCheckBox;
    FReleaseNotesCheck: TCheckBox;
    FUpdatingReleaseNotesCheck: Boolean;
    FUpdatingAutoCheck: Boolean;
    FUpdatingTabPreviewCheck: Boolean;
    FPageEdit: TEdit;
    FPageEditCommitted: Boolean;
    FLastStatusPage: Integer;
    FLastStatusCount: Integer;
    FZoomEdit: TEdit;
    FPageStatusTimer: TTimer;
    FLayoutReady: Boolean;
    FCommandIndex: array[-192..262] of TList;
    FUpdateDepth: Integer;
    FWidthsPending: Boolean;
    FViewportPending: Boolean;
    FMeasuringWidths: Boolean;
    FChangingCollapseLayout: Boolean;
    FMeasuredPPI: Integer;
    FFourKGeometryApplied: Boolean;
    FWQHDGeometryApplied, FApplyingRibbonGeometry: Boolean;
    FWQHDGroupHeight, FWQHDCaptionHeight: Integer;
    FBaseRibbonBounds: TDictionary<TControl, TRect>;
    FScrollBack, FScrollForward: TButton;
    FOverflowMenu: TPopupMenu;
    FDesignMenu: TPopupMenu;
    FBookmarkMenu: TPopupMenu;
    FSelectedDesign: Integer;
    FDesignPreviews: array[153..157] of Vcl.Graphics.TBitmap;
    FDesignPreviewPPI: Integer;
    FOverflowImages: TImageList;
    FFavorites: TStringList;
    FFavoriteDefault: Boolean;
    FFavoriteMenu: TPopupMenu;
    FFavoriteList: TListBox;
    FFavoriteSource: Integer;
    procedure WMRebuildFavorites(var Message: TMessage); message WM_APP + 531;
    procedure FavoriteListAction(Sender: TObject);
    procedure LoadFavorites;
    procedure SaveFavorites;
    procedure RebuildFavorites;
    procedure FavoriteMouseUp(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure FavoriteMenuClick(Sender: TObject);
    procedure ManageFavorites(Sender: TObject);
    procedure FavoriteListMoved(A, B: Integer);
    procedure FavoriteListRefresh;
    function FavoriteOriginal(Id: Integer): TRibbonSpeedButton;
    procedure PrepareDesignPreviews;
    procedure DesignMeasureItem(Sender: TObject; ACanvas: TCanvas;
      var Width, Height: Integer);
    procedure DesignDrawItem(Sender: TObject; ACanvas: TCanvas;
      ARect: TRect; Selected: Boolean);
    procedure ShowDesignMenu(Sender: TObject);
    procedure ShowBookmarkMenu(Sender: TObject);
    procedure AddBookmarkMenuItems(ParentItem: TMenuItem);
    procedure DesignMenuClick(Sender: TObject);
    procedure AddDesignMenuItems(ParentItem: TMenuItem);
    procedure BuildCommandIndex;
    function CommandControls(CommandId: Integer): TList;
    procedure FitRibbonWidths;
    function AddOverflowIcon(CommandId: Integer; Enabled: Boolean): Integer;
    procedure ShowOverflow(Sender: TObject);
    procedure OverflowCommand(Sender: TObject);
    procedure UpdateGroupViewport;
    procedure CaptureBaseRibbonGeometry;
    procedure RestoreBaseRibbonGeometry;
    procedure ApplyWQHDGeometry;
    procedure ApplyHighDpiGeometry;
    procedure ApplyFourKGeometry;
    function ExpandedRibbonHeight: Integer;
    procedure PageEditKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure ZoomEditKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure PageStatusTick(Sender: TObject);
    procedure CollapseClick(Sender: TObject);
    procedure TabDoubleClick(Sender: TObject);
    procedure SetCollapsed(Value: Boolean);
    procedure TabClick(Sender: TObject);
    procedure FileTabMouseUp(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure UpdateFileTabHint;
    procedure CommandClick(Sender: TObject);
    procedure TabPreviewCheckClick(Sender: TObject);
    procedure UpdateAutoCheckClick(Sender: TObject);
    procedure ReleaseNotesCheckClick(Sender: TObject);
    procedure ComboChanged(Sender: TObject);
    procedure FitPageClick(Sender: TObject);
    procedure ShowTab(Index: Integer);
    procedure AddTab(const ACaption: string);
    procedure AddGroup(TabIndex: Integer; const ACaption: string);
    procedure AddCommand(TabIndex, CommandId: Integer; const ACaption: string;
      IsCombo: Boolean);
    procedure BuildRibbon;
    procedure LayoutGroups;
    procedure LoadGlyph(Button: TSpeedButton; CommandId: Integer);
    procedure RefreshCommandIcons;
    function ResolveIconFile(CommandId: Integer; Large, Enabled: Boolean): string;
    function DisplayCaption(CommandId: Integer; const Caption: string): string;
    procedure UpdateTabColors;
    function FindCommand(CommandId: Integer): TControl;
  protected
    procedure Resize; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure BeginCommandUpdate;
    procedure EndCommandUpdate;
    procedure PrepareInitialLayout;
    procedure ApplyPalette(Background, TextColor, Accent: TColor);
    procedure SetCommandEnabled(CommandId: Integer; Enabled: Boolean);
    procedure SetCommandOrange(CommandId: Integer; Active: Boolean);
    procedure SetCommandChecked(CommandId: Integer; Checked: Boolean);
    procedure SetMeasurementUnit(UnitIndex: Integer);
    procedure SetSelectedDesign(DesignCommandId: Integer);
    procedure SetCommandSelected(CommandId: Integer; Selected: Boolean);
    procedure SetStandaloneOptionsVisible(Visible: Boolean);
    procedure SetCommandText(CommandId: Integer; const ACaption, AHint: string);
    procedure RefreshLanguage;
    procedure SetTabPreviewChecked(Value: Boolean);
    procedure SetUpdateAutoChecked(Value: Boolean);
    procedure SetReleaseNotesChecked(Value: Boolean);
    procedure SetComboValue(CommandId: Integer; const Value: string);
    procedure SetComboItems(CommandId: Integer; const Values: array of string);
    procedure SetPageStatus(APage, ACount: Integer);
    procedure SetZoomPercent(APercent: Integer; AEnabled: Boolean; AViewMode: Integer = -1);
    procedure SelectTab(Index: Integer);
    procedure SetDocumentTools(AImage, APDF: Boolean);
    function ActiveTabIndex: Integer;
    property OnCommand: TVCLRibbonCommandEvent read FOnCommand write FOnCommand;
    property Collapsed: Boolean read FCollapsed write SetCollapsed;
    property OnCollapseChanged: TNotifyEvent read FOnCollapseChanged write FOnCollapseChanged;
    property OnCollapseChanging: TNotifyEvent read FOnCollapseChanging write FOnCollapseChanging;
    property OnCollapseFinished: TNotifyEvent read FOnCollapseFinished write FOnCollapseFinished;
  end;

implementation

uses System.IniFiles, Vcl.Forms, uPDFPortablePaths, uFreePDF64PDFiumView;

const
  // Gemeinsame, kompakte Grundmaße für alle Registerkarten inkl. Favoriten.
  RB_TAB_HEIGHT = 28;
  RB_GROUP_TOP = 3;
  RB_GROUP_HEIGHT = 104;
  RB_GROUP_CAPTION_HEIGHT = 16;
  // Weniger Freiraum zwischen den Gruppen, nicht zwischen den Befehlen.
  RB_GROUP_GAP = 0; // Gruppen stoßen direkt an die senkrechte Trennlinie.
  RB_GROUP_SIDE_PAD = 0;
  RB_GROUP_COLUMN_GAP = 3;
  RB_GROUP_CAPTION_INSET = 0;
  RB_GROUP_BEVEL_WIDTH = 1;
  // Bewaehrte Breite der grossen Ribbon-Buttons aus der Referenzversion.
  RB_BUTTON_MIN_WIDTH = 42;
  RB_BUTTON_TEXT_PAD = 12;
  RB_COMPACT_EDGE_PAD = 8;
  RB_ROW_TOP = 4;
  RB_ROW_STEP = 27;
  RB_ROW_HEIGHT = 26;
  RB_LARGE_HEIGHT = RB_GROUP_HEIGHT - RB_GROUP_CAPTION_HEIGHT - 2 * RB_ROW_TOP;
  RB_DIVIDER_HEIGHT = 2;
  RB_BOTTOM_GAP = 2;
  // 4K: horizontale DPI-Skalierung und Schriften unverändert,
  // nur den Befehlsbereich vertikal kompakter anordnen.
  RB_4K_TAB_SCALE = 175;
  RB_4K_CONTENT_SCALE = 155;
  RB_4K_CAPTION_SCALE = 175;
  // 125 %: Leerraum reduzieren, nicht die 24-/32-Pixel-Symbole oder
  // die Hoehe der drei Befehlszeilen. Native Edit-/Combohoehen respektieren.
  RB_WQHD_PPI = 120;
  RB_WQHD_TAB_HEIGHT = 20;
  RB_WQHD_GROUP_TOP = 1;
  RB_WQHD_ROW_TOP = 0;
  RB_WQHD_GROUP_MIN_HEIGHT = 96;
  RB_WQHD_BOTTOM_GAP = 0;

type
  TRibbonComboBoxAccess = class(TComboBox);

  // Die Linie ist Teil der Beschriftung, kein zusätzliches Steuerelement.
  TRibbonGroupCaption = class(TLabel)
  protected
    procedure Paint; override;
  end;

  // Echte einpixelige Linie anstelle der zweifarbigen 3D-Bevel-Kante.
  TRibbonGroupDivider = class(TBevel)
  private
    FInk: TColor;
  protected
    procedure Paint; override;
  public
    procedure SetInk(AColor: TColor);
  end;

  TFavoriteMoveEvent = procedure(A, B: Integer) of object;
  TFavoriteReorderList = class(TListBox)
  private
    FPressed, FDragging: Boolean;
    FStart, FCurrent, FDownY, FOffset, FMouseY: Integer;
    FOnMoved: TFavoriteMoveEvent;
    FSelectionColor, FSelectionText: TColor;
    procedure DrawFavoriteItem(Control: TWinControl; Index: Integer;
      Rect: TRect; State: TOwnerDrawState);
    procedure FinishMove(Commit: Boolean);
    procedure MovePreview(Y: Integer);
    procedure PaintPreview;
  protected
    procedure WndProc(var Message: TMessage); override;
  public
    procedure ApplySelectionPalette(AColor, AText: TColor);
    property OnMoved: TFavoriteMoveEvent read FOnMoved write FOnMoved;
  end;


{$R RibbonIconsTablerEmbedded.res}

function LoadEmbeddedRibbonBitmap(ABitmap: Vcl.Graphics.TBitmap;
  const AName: string): Boolean;
var
  ResourceName: string;
  ResourceStream: TResourceStream;
  Data: TMemoryStream;
begin
  Result := False;
  ResourceName := UpperCase(ChangeFileExt(ExtractFileName(AName), ''));
  ResourceName := StringReplace(ResourceName, '-', '_NEG_', [rfReplaceAll]);
  if ResourceName = '' then Exit;
  if FindResource(HInstance, PChar(ResourceName), RT_RCDATA) = 0 then Exit;
  ResourceStream := TResourceStream.Create(HInstance, ResourceName, RT_RCDATA);
  try
    // RCDATA enthält vollständige BMP-Dateien einschließlich Dateikopf.
    Data := TMemoryStream.Create;
    try
      Data.CopyFrom(ResourceStream, 0);
      Data.Position := 0;
      ABitmap.LoadFromStream(Data);
      ABitmap.TransparentMode := tmFixed;
      ABitmap.TransparentColor := clFuchsia;
      ABitmap.Transparent := True;
      Result := True;
    finally
      Data.Free;
    end;
  finally
    ResourceStream.Free;
  end;
end;


function DetailedRibbonHint(CommandId: Integer): string;
begin
  Result := '';
  case CommandId of
    103: if SameText(PDFLanguage, 'en') then Result := 'Open PDF documents or supported images in a new tab.' else Result := 'Öffnet PDF-Dateien oder unterstützte Bilder in einer neuen Registerkarte.';
    104: if SameText(PDFLanguage, 'en') then Result := 'Save changes to the open PDF document. Shortcut: Ctrl+S.' else Result := 'Speichert Änderungen am geöffneten PDF-Dokument. Tastenkürzel: Strg+S.';
    237: if SameText(PDFLanguage, 'en') then Result := 'Select PDF and image files to attach to a new email.' else Result := 'Wählt PDFs und Bilder als Anhänge einer neuen E-Mail aus.';
    105: if SameText(PDFLanguage, 'en') then Result := 'Print the current document or image using the Windows print dialog.' else Result := 'Druckt das aktuell geöffnete Dokument oder Bild über den Windows-Druckdialog.';
    108: if SameText(PDFLanguage, 'en') then Result := 'Open the manager for saved workspaces. Search, load, rename or delete workspaces here.' else Result := 'Öffnet die Verwaltung gespeicherter Arbeitsbereiche. Hier können Sie Arbeitsbereiche suchen, laden, umbenennen und löschen.';
    196: if SameText(PDFLanguage, 'en') then Result := 'Save the current set of open documents as a workspace.' else Result := 'Speichert die aktuelle Zusammenstellung geöffneter Dokumente als Arbeitsbereich.';
    110: if SameText(PDFLanguage, 'en') then Result := 'Search for text in the current PDF and jump to matching results.' else Result := 'Sucht nach Text im aktuell geöffneten PDF und ermöglicht den Sprung zu Fundstellen.';
    111: if SameText(PDFLanguage, 'en') then Result := 'Search for text across all open PDF documents and display matching results.' else Result := 'Durchsucht alle geöffneten PDF-Dokumente nach Text und zeigt die Fundstellen dokumentübergreifend an.';
    114: if SameText(PDFLanguage, 'en') then Result := 'Show or hide page thumbnails for the current PDF document.' else Result := 'Blendet die Seitenminiaturen des aktuellen PDF-Dokuments ein oder aus.';
    115: if SameText(PDFLanguage, 'en') then Result := 'Fit the PDF page to the available viewing area. Use the dropdown below to choose a zoom mode.' else Result := 'Passt die PDF-Seite an den verfügbaren Anzeigebereich an. Im Auswahlfeld darunter können Sie den Zoommodus ändern.';
    116: if SameText(PDFLanguage, 'en') then Result := 'Increase the zoom level of the current document.' else Result := 'Vergrößert die Ansicht des aktuellen Dokuments schrittweise.';
    117: if SameText(PDFLanguage, 'en') then Result := 'Decrease the zoom level of the current document.' else Result := 'Verkleinert die Ansicht des aktuellen Dokuments schrittweise.';
    214: if SameText(PDFLanguage, 'en') then Result := 'Reset the document zoom to 100 percent.' else Result := 'Setzt die Dokumentansicht auf 100 Prozent Vergrößerung.';
    215: if SameText(PDFLanguage, 'en') then Result := 'Display PDF pages in a two-page view.' else Result := 'Zeigt PDF-Seiten in einer doppelseitigen Ansicht an.';
    216: if SameText(PDFLanguage, 'en') then Result := 'Switch the document display to page-by-page viewing.' else Result := 'Wechselt die Seitenanzeige in den seitenweisen Modus.';
    217: if SameText(PDFLanguage, 'en') then Result := 'Drag with the left mouse button to pan the PDF. Middle-button drag or Alt + left drag also works without activating this tool.' else Result := 'PDF mit gedrückter linker Maustaste verschieben. Mittlere Maustaste oder Alt + linke Maustaste funktionieren auch ohne aktiviertes Handwerkzeug.';
    230: if SameText(PDFLanguage, 'en') then Result := 'Go to the previous form field.' else Result := 'Wechselt zum vorherigen Formularfeld.';
    231: if SameText(PDFLanguage, 'en') then Result := 'Go to the next form field.' else Result := 'Wechselt zum nächsten Formularfeld.';
    232: if SameText(PDFLanguage, 'en') then Result := 'Check required form fields.' else Result := 'Prüft die Pflichtfelder des Formulars.';
    233: if SameText(PDFLanguage, 'en') then Result := 'Delete the current page.' else Result := 'Löscht die aktuelle Seite.';
    234: if SameText(PDFLanguage, 'en') then Result := 'Rotate the page 90° right.' else Result := 'Dreht die Seite um 90° nach rechts.';
    235: if SameText(PDFLanguage, 'en') then Result := 'Rotate the page 90° left.' else Result := 'Dreht die Seite um 90° nach links.';
    238: if SameText(PDFLanguage, 'en') then Result := 'Insert all pages of another PDF before the current or first selected page.' else Result := 'Fügt alle Seiten einer anderen PDF vor der aktuellen oder ersten markierten Seite ein.';
    239: if SameText(PDFLanguage, 'en') then Result := 'Insert all pages of another PDF after the current or first selected page.' else Result := 'Fügt alle Seiten einer anderen PDF nach der aktuellen oder ersten markierten Seite ein.';
    236: if SameText(PDFLanguage, 'en') then Result := 'Extract the current page.' else Result := 'Extrahiert die aktuelle Seite.';
    210: if SameText(PDFLanguage, 'en') then Result := 'Go to the previous page of the current PDF document.' else Result := 'Wechselt zur vorherigen Seite des aktuellen PDF-Dokuments.';
    211: if SameText(PDFLanguage, 'en') then Result := 'Go to the next page of the current PDF document.' else Result := 'Wechselt zur nächsten Seite des aktuellen PDF-Dokuments.';
    212: if SameText(PDFLanguage, 'en') then Result := 'Enter a page number and press Enter to jump directly to that page.' else Result := 'Geben Sie eine Seitennummer ein und drücken Sie Enter, um direkt zu dieser Seite zu springen.';
    201: if SameText(PDFLanguage, 'en') then Result := 'Zoom out of the open image.' else Result := 'Verkleinert die Ansicht des geöffneten Bildes.';
    202: if SameText(PDFLanguage, 'en') then Result := 'Zoom in on the open image.' else Result := 'Vergrößert die Ansicht des geöffneten Bildes.';
    203: if SameText(PDFLanguage, 'en') then Result := 'Rotate the open image 90 degrees counterclockwise.' else Result := 'Dreht das geöffnete Bild um 90 Grad nach links.';
    204: if SameText(PDFLanguage, 'en') then Result := 'Rotate the open image 90 degrees clockwise.' else Result := 'Dreht das geöffnete Bild um 90 Grad nach rechts.';
    205: if SameText(PDFLanguage, 'en') then Result := 'Fit the entire image within the available window.' else Result := 'Zeigt das gesamte Bild passend im verfügbaren Fenster an.';
    206: if SameText(PDFLanguage, 'en') then Result := 'Fit the image to the width of the window.' else Result := 'Passt die Bildanzeige an die Breite des Fensters an.';
    207: if SameText(PDFLanguage, 'en') then Result := 'Display the image at its original size.' else Result := 'Zeigt das Bild in seiner Originalgröße an.';
    208: if SameText(PDFLanguage, 'en') then Result := 'Save the currently displayed image.' else Result := 'Speichert das aktuell angezeigte Bild.';
    209: if SameText(PDFLanguage, 'en') then Result := 'Open the print dialog for the currently displayed image.' else Result := 'Öffnet den Druckdialog für das aktuell angezeigte Bild.';
    218: if SameText(PDFLanguage, 'en') then Result := 'Display the previous page of a multipage TIFF file.' else Result := 'Zeigt die vorherige Seite einer mehrseitigen TIFF-Datei.';
    219: if SameText(PDFLanguage, 'en') then Result := 'Display the next page of a multipage TIFF file.' else Result := 'Zeigt die nächste Seite einer mehrseitigen TIFF-Datei.';
    119: if SameText(PDFLanguage, 'en') then Result := 'Split the document view to display two PDF views side by side.' else Result := 'Teilt die Dokumentansicht, um zwei PDF-Ansichten nebeneinander zu verwenden.';
    120: if SameText(PDFLanguage, 'en') then Result := 'Open a visual comparison of two PDF views to identify differences.' else Result := 'Öffnet den visuellen Vergleich zweier PDF-Ansichten, um Unterschiede zu erkennen.';
    229: if SameText(PDFLanguage, 'en') then Result := 'Enable editing of existing PDF objects in the current document.' else Result := 'Aktiviert die Bearbeitung vorhandener PDF-Objekte im aktuellen Dokument.';
    123: if SameText(PDFLanguage, 'en') then Result := 'Insert new text at a chosen position on the PDF page.' else Result := 'Fügt einen neuen Text an einer ausgewählten Position auf der PDF-Seite ein.';
    124: if SameText(PDFLanguage, 'en') then Result := 'Highlight selected text on the PDF page.' else Result := 'Markiert ausgewählten Text auf der PDF-Seite farbig.';
    126: if SameText(PDFLanguage, 'en') then Result := 'Add a comment at a chosen position on the PDF page.' else Result := 'Fügt an einer ausgewählten Stelle der PDF-Seite einen Kommentar hinzu.';
    127: if SameText(PDFLanguage, 'en') then Result := 'Open the list for viewing and managing comments in the PDF.' else Result := 'Öffnet die Übersicht zum Anzeigen und Verwalten der Kommentare im PDF.';
    129: if SameText(PDFLanguage, 'en') then Result := 'Undo the last supported editing action.' else Result := 'Macht die letzte unterstützte Bearbeitung rückgängig.';
    130: if SameText(PDFLanguage, 'en') then Result := 'Redo the last undone editing action.' else Result := 'Stellt die zuletzt rückgängig gemachte Bearbeitung wieder her.';
    168: if SameText(PDFLanguage, 'en') then Result := 'Draw a freehand annotation on the PDF page.' else Result := 'Zeichnet eine Freihandmarkierung auf der PDF-Seite.';
    169: if SameText(PDFLanguage, 'en') then Result := 'Draw a straight line on the PDF page.' else Result := 'Zeichnet eine gerade Linie auf der PDF-Seite.';
    170: if SameText(PDFLanguage, 'en') then Result := 'Draw a rectangular annotation on the PDF page.' else Result := 'Zeichnet eine rechteckige Markierung auf der PDF-Seite.';
    171: if SameText(PDFLanguage, 'en') then Result := 'Draw an elliptical annotation on the PDF page.' else Result := 'Zeichnet eine elliptische Markierung auf der PDF-Seite.';
    172: if SameText(PDFLanguage, 'en') then Result := 'Choose the line thickness for drawn annotations.' else Result := 'Wählt die Strichstärke für Linien und gezeichnete Markierungen.';
    173: if SameText(PDFLanguage, 'en') then Result := 'Choose the color for lines and drawn annotations.' else Result := 'Wählt die Farbe für Linien und gezeichnete Markierungen.';
    174: if SameText(PDFLanguage, 'en') then Result := 'Choose the font family for newly inserted text.' else Result := 'Wählt die Schriftart für neu eingefügten Text.';
    175: if SameText(PDFLanguage, 'en') then Result := 'Choose the font size for newly inserted text.' else Result := 'Wählt die Schriftgröße für neu eingefügten Text.';
    176: if SameText(PDFLanguage, 'en') then Result := 'Choose the text color for newly inserted text.' else Result := 'Wählt die Textfarbe für neu eingefügten Text.';
    184: if SameText(PDFLanguage, 'en') then Result := 'Preview a visual redaction. The underlying text is not permanently removed at this stage.' else Result := 'Zeigt eine optische Schwärzung als Vorschau. Der zugrunde liegende Text ist damit noch nicht endgültig entfernt.';
    133: if SameText(PDFLanguage, 'en') then Result := 'Insert an image at a chosen position on the PDF page.' else Result := 'Fügt ein Bild an einer ausgewählten Position auf der PDF-Seite ein.';
    134: if SameText(PDFLanguage, 'en') then Result := 'Insert a handwritten or saved signature on the PDF page.' else Result := 'Fügt eine handschriftliche oder gespeicherte Unterschrift auf der PDF-Seite ein.';
    135: if SameText(PDFLanguage, 'en') then Result := 'Create a clickable hyperlink at a chosen position on the PDF page.' else Result := 'Erstellt einen anklickbaren Hyperlink an einer ausgewählten Stelle der PDF-Seite.';
    177: if SameText(PDFLanguage, 'en') then Result := 'Display existing PDF hyperlinks and manage them.' else Result := 'Zeigt vorhandene PDF-Hyperlinks an und ermöglicht ihre Verwaltung.';
    137: if SameText(PDFLanguage, 'en') then Result := 'Add a text watermark to the PDF document.' else Result := 'Fügt ein Textwasserzeichen in das PDF-Dokument ein.';
    138: if SameText(PDFLanguage, 'en') then Result := 'Add an image watermark to the PDF document.' else Result := 'Fügt ein Bild als Wasserzeichen in das PDF-Dokument ein.';
    141: if SameText(PDFLanguage, 'en') then Result := 'Display document properties and technical information about the open PDF (Ctrl+D).' else Result := 'Zeigt Dokumenteigenschaften und technische Informationen zum geöffneten PDF (Strg+D).';
    142: if SameText(PDFLanguage, 'en') then Result := 'Display embedded PDF attachments and tools to manage them.' else Result := 'Zeigt eingebettete PDF-Anlagen an und bietet Funktionen zu ihrer Verwaltung.';
    145: if SameText(PDFLanguage, 'en') then Result := 'Activate the measuring tool to measure distances on the PDF page.' else Result := 'Aktiviert das Messwerkzeug, um Abstände auf der PDF-Seite zu messen.';
    178: if SameText(PDFLanguage, 'en') then Result := 'Set the scale used for measurements on PDF pages.' else Result := 'Legt den Maßstab für Messungen auf PDF-Seiten fest.';
    179: if SameText(PDFLanguage, 'en') then Result := 'Choose the display color for measurement annotations.' else Result := 'Wählt die Darstellungsfarbe für Messmarkierungen.';
    180: if SameText(PDFLanguage, 'en') then Result := 'Generate a report of measurements, including CSV output.' else Result := 'Erstellt einen Bericht über die Messungen, einschließlich CSV-Ausgabe.';
    146: if SameText(PDFLanguage, 'en') then Result := 'Marks sensitive areas on the PDF page for redaction.' else Result := 'Markiert sensible Bereiche auf der PDF-Seite für die Schwärzung.';
    194: if SameText(PDFLanguage, 'en') then Result := 'Permanently apply prepared redactions. Review the marked areas before proceeding.' else Result := 'Wendet die vorbereiteten Schwärzungen endgültig an. Prüfen Sie die markierten Bereiche vor dem Ausführen.';
    181: if SameText(PDFLanguage, 'en') then Result := 'Use millimeters as the measurement unit.' else Result := 'Verwendet Millimeter als Einheit für Messungen.';
    182: if SameText(PDFLanguage, 'en') then Result := 'Use centimeters as the measurement unit.' else Result := 'Verwendet Zentimeter als Einheit für Messungen.';
    183: if SameText(PDFLanguage, 'en') then Result := 'Use inches as the measurement unit.' else Result := 'Verwendet Zoll als Einheit für Messungen.';
    153: if SameText(PDFLanguage, 'en') then Result := 'Choose the user interface theme.' else Result := 'Design der Benutzeroberfläche auswählen.';
    154: if SameText(PDFLanguage, 'en') then Result := 'Switch the user interface to the modern light theme.' else Result := 'Wechselt zum hellen, modernen Design der Benutzeroberfläche.';
    155: if SameText(PDFLanguage, 'en') then Result := 'Switch the user interface to the classic gray theme.' else Result := 'Wechselt zum klassisch grauen Design der Benutzeroberfläche.';
    156: if SameText(PDFLanguage, 'en') then Result := 'Switch the user interface to the classic blue theme.' else Result := 'Wechselt zum klassisch blauen Design der Benutzeroberfläche.';
    157: if SameText(PDFLanguage, 'en') then Result := 'Switch the user interface to the ice-gray theme.' else Result := 'Wechselt zum eisgrauen Design der Benutzeroberfläche.';
    159: if SameText(PDFLanguage, 'en') then Result := 'Switch the user interface language to German.' else Result := 'Stellt die Benutzeroberfläche auf Deutsch um.';
    160: if SameText(PDFLanguage, 'en') then Result := 'Switch the user interface language to English.' else Result := 'Stellt die Benutzeroberfläche auf Englisch um.';
    223: if SameText(PDFLanguage, 'en') then Result := 'Check now whether a newer version of FreePDF64 Viewer is available.' else Result := 'Prüft jetzt, ob eine neuere Version des FreePDF64-Viewers verfügbar ist.';
    262: if SameText(PDFLanguage, 'en') then Result := 'Show the release notes the next time the viewer starts.' else Result := 'Zeigt die Neuerungen beim nächsten Start des Viewers an.';
    149: if SameText(PDFLanguage, 'en') then Result := 'Open the feature guide with explanations of available tools and commands (F1).' else Result := 'Öffnet die Funktionsübersicht mit Beschreibungen der verfügbaren Werkzeuge und Befehle (F1).';
    150: if SameText(PDFLanguage, 'en') then Result := 'Show version information and other details about FreePDF64 Viewer Portable.' else Result := 'Zeigt Versionsinformationen und weitere Angaben zu FreePDF64-Viewer Portable.';
    167: if SameText(PDFLanguage, 'en') then Result := 'Return to the home page with recent files and workspaces.' else Result := 'Wechselt zur Startseite mit zuletzt geöffneten Dateien und Arbeitsbereichen.';
    163: if SameText(PDFLanguage, 'en') then Result := 'Reload the current PDF from disk and discard unsaved changes.' else Result := 'Lädt das aktuelle PDF erneut von der Festplatte und verwirft ungespeicherte Änderungen.';
    225: if SameText(PDFLanguage, 'en') then Result := 'Choose whether the viewer starts automatically with Windows.' else Result := 'Legt fest, ob der Viewer zusammen mit Windows gestartet werden soll.';
    226: if SameText(PDFLanguage, 'en') then Result := 'Choose whether the viewer starts minimized.' else Result := 'Legt fest, ob der Viewer beim Programmstart minimiert geöffnet wird.';
    227: if SameText(PDFLanguage, 'en') then Result := 'Choose whether the viewer stays in the Windows notification area when closed.' else Result := 'Legt fest, ob der Viewer beim Schließen im Windows-Infobereich weiterläuft.';
    240: if SameText(PDFLanguage, 'en') then Result := 'Ask before restoring the last session.' else Result := 'Vor dem Wiederherstellen der letzten Sitzung nachfragen.';
    241: if SameText(PDFLanguage, 'en') then Result := 'Restore the last session without asking.' else Result := 'Letzte Sitzung ohne Nachfrage wiederherstellen.';
    242: if SameText(PDFLanguage, 'en') then Result := 'Start on the home page without asking.' else Result := 'Ohne Nachfrage mit der Startseite beginnen.';
    228: if SameText(PDFLanguage, 'en') then Result := 'Open settings for associating PDF files with FreePDF64 Viewer.' else Result := 'Öffnet die Einstellungen zum Verknüpfen von PDF-Dateien mit FreePDF64-Viewer.';
    259: if SameText(PDFLanguage, 'en') then Result := 'Save an AES-256 encrypted PDF copy.' else Result := 'Speichert eine AES-256-verschlüsselte PDF-Kopie.';
    261: if SameText(PDFLanguage, 'en') then Result := 'Find and restore previously viewed PDF pages.' else Result := 'Bereits betrachtete PDF-Seiten suchen und Leseposition wiederherstellen.';
    260: if SameText(PDFLanguage, 'en') then Result := 'Reduce PDF size and save a smaller checked copy.' else Result := 'Reduziert die PDF-Dateigröße und speichert eine geprüfte kleinere Kopie.';
    220: if SameText(PDFLanguage, 'en') then Result := 'Save the current PDF under a new filename or location.' else Result := 'Speichert das aktuelle PDF unter einem neuen Dateinamen oder Speicherort.';
    -191: if SameText(PDFLanguage, 'en') then Result := 'Export PDF pages as image files, such as PNG, JPEG or TIFF.' else Result := 'Exportiert PDF-Seiten als Bilddateien, beispielsweise PNG, JPEG oder TIFF.';
    -192: if SameText(PDFLanguage, 'en') then Result := 'Export text from PDF pages to a text file.' else Result := 'Exportiert den Text aus PDF-Seiten in eine Textdatei.';
    143: if SameText(PDFLanguage, 'en') then Result := 'Extract images embedded in PDF pages into separate files.' else Result := 'Extrahiert in PDF-Seiten eingebettete Bilder in separate Dateien.';
    224: if SameText(PDFLanguage, 'en') then Result := 'Merge multiple PDF files into a new PDF document.' else Result := 'Führt mehrere PDF-Dateien zu einem neuen PDF-Dokument zusammen.';
    165: if SameText(PDFLanguage, 'en') then Result := 'Exit FreePDF64 Viewer Portable.' else Result := 'Beendet FreePDF64-Viewer Portable.';
  end;
end;

function RibbonGermanText(const S: string): string;
begin
  Result := S;
  // Übersetzte Oberflächentexte auf ihre deutschen Ausgangsschlüssel zurückführen. Dies gilt auch
  // Dadurch lassen sich dynamische Befehlsbeschriftungen ohne Zustandsverlust aktualisieren.
  begin
    if S = 'Favorites' then Result := 'Favoriten'
    else if S = 'Comment' then Result := 'Kommentar'
    else if S = 'Fill' then Result := 'Ausfüllen'
    else if S = 'Page' then Result := 'Seite'
        else if S = 'Links' then Result := 'Verknüpfungen'
    else if S = 'Attachments' then Result := 'Anlagen'
    else if S = 'Signatures' then Result := 'Unterschriften'
    else if S = 'Management' then Result := 'Verwaltung'
    else if S = 'Comments' then Result := 'Kommentare'
    else if S = 'Forms' then Result := 'Formulare'
    else if S = 'Form navigation' then Result := 'Formularnavigation'
    else if S = 'Form validation' then Result := 'Formularprüfung'
    else if S = 'Previous field' then Result := 'Vorheriges Feld'
    else if S = 'Next field' then Result := 'Nächstes Feld'
    else if S = 'Check required fields' then Result := 'Pflichtfelder prüfen'
    else if S = 'Organize pages' then Result := 'Seitenverwaltung'
    else if S = 'Protection' then Result := 'Schutz'
    else if S = 'Export' then Result := 'Export'
    else if S = 'File' then Result := 'Datei'
    else if S = 'Start' then Result := 'Start'
    else if S = 'View' then Result := 'Ansicht'
    else if S = 'Edit' then Result := 'Bearbeiten'
    else if S = 'Objects' then Result := 'Objekte'
    else if S = 'Help' then Result := 'Hilfe'
    else if S = 'Display' then Result := 'Anzeigen'
    else if S = 'Pages' then Result := 'Seiten'
    else if S = 'Personal bookmarks' then Result := 'Persönliche Lesezeichen'
    else if S = 'Bookmarks' then Result := 'Lesezeichen'
    else if S = 'Graphics' then Result := 'Bilder'
    else if S = 'Compare' then Result := 'Vergleichen'
    else if S = 'Text' then Result := 'Text'
    else if S = 'Annotations' then Result := 'Anmerkungen'
    else if S = 'Changes' then Result := 'Änderungen'
    else if S = 'Drawing' then Result := 'Zeichnen'
    else if S = 'Drawing options' then Result := 'Zeichenoptionen'
    else if S = 'PDF objects' then Result := 'PDF-Objekte'
    else if S = 'Font' then Result := 'Schrift'
    else if S = 'Watermarks' then Result := 'Wasserzeichen'
    else if S = 'Document' then Result := 'Dokument'
    else if S = 'Measurement' then Result := 'Messung'
    else if S = 'Redaction' then Result := 'Schwärzung'
    else if S = 'Units' then Result := 'Einheiten'
    else if S = 'Tabs' then Result := 'Registerkarten'
    else if S = 'Theme' then Result := 'Design'
    else if S = 'Language' then Result := 'Sprache / Language'
    else if S = 'Information' then Result := 'Information'
    else if S = 'General' then Result := 'Allgemein'
    else if S = 'Options' then Result := 'Optionen'
    else if S = 'Start with Windows' then Result := 'Mit Windows starten'
    else if S = 'Session restoration' then Result := 'Sitzungswiederherstellung'
    else if S = 'Ask again' then Result := 'Erneute Nachfrage'
    else if S = 'Restore automatically' then Result := 'Automatisch wiederherstellen'
    else if S = 'Open home page without asking' then Result := 'Startseite ohne Nachfrage'
    else if S = 'Start minimized' then Result := 'Beim Start minimieren'
    else if S = 'Minimize to notification area on close' then Result := 'Beim Schließen in den Infobereich'
    else if S = 'Associate PDFs...' then Result := 'PDFs verknüpfen...'
    else if S = 'Associate PDF files with FreePDF64 Viewer...' then Result := 'PDF-Dateien mit dem FreePDF64-Viewer verknüpfen...'
    else if S = 'Workspaces' then Result := 'Arbeitsbereiche'
    else if S = 'Search' then Result := 'Suche'
    else if S = 'Save / Export' then Result := 'Speichern / Export'
    else if S = 'Program' then Result := 'Programm'
    else if S = 'Open' then Result := 'Öffnen'
    else if S = 'Save' then Result := 'Speichern'
    else if S = 'Send' then Result := 'Senden'
    else if S = 'Send by email...' then Result := 'Per E-Mail senden...'
    else if S = 'Print' then Result := 'Drucken'
    else if S = 'Manage workspaces' then Result := 'Arbeitsbereiche verwalten'
    else if S = 'Save workspace' then Result := 'Arbeitsbereich speichern'
    else if S = 'Search PDF' then Result := 'PDF durchsuchen'
    else if S = 'Search all PDFs' then Result := 'Alle PDFs durchsuchen'
    else if S = 'Thumbnails' then Result := 'Miniaturen'
    else if S = 'Fit page' then Result := 'Seite anpassen'
    else if S = 'Default view' then Result := 'Standardansicht'
    else if S = 'Default layout' then Result := 'Standardlayout'
    else if S = 'Default page display' then Result := 'Standardseitenanzeige'
    else if S = 'Automatic' then Result := 'Automatisch'
    else if S = 'Single-page view' then Result := 'Einzelansicht'
    else if S = 'Page by page' then Result := 'Seitenweise'
    else if S = 'Default zoom' then Result := 'Standardvergrößerung'
    else if S = 'Page height' then Result := 'Seitenhöhe'
    else if S = 'Last zoom' then Result := 'Letzte Vergrößerung'
    else if S = 'Zoom +' then Result := 'Zoom +'
    else if S = 'Zoom -' then Result := 'Zoom -'
    else if S = '100%' then Result := '100%'
    else if S = 'Two-page view' then Result := 'Doppelansicht'
    else if S = 'Single page' then Result := 'Einzelansicht'
    else if S = 'Continuous' then Result := 'Durchgehend'
    else if S = 'Single page scrolling' then Result := 'Seitenweise'
    else if S = 'Hand tool' then Result := 'Handwerkzeug'
    else if S = 'Previous page' then Result := 'Vorherige Seite'
    else if S = 'Next page' then Result := 'Nächste Seite'
    else if S = 'Zoom in' then Result := 'Bild vergrößern'
    else if S = 'Zoom out' then Result := 'Bild verkleinern'
    else if S = 'Whole image' then Result := 'Ganzes Bild'
    else if S = 'Rotate right' then Result := 'Bild rechts drehen'
    else if S = 'Rotate left' then Result := 'Bild links drehen'
    else if S = 'Fit width' then Result := 'Bildbreite'
    else if S = 'Original size' then Result := 'Originalgröße'
    else if S = 'Save image' then Result := 'Bild speichern'
    else if S = 'Print image' then Result := 'Bild drucken'
    else if S = 'Prev. TIFF' then Result := 'TIFF zurück'
    else if S = 'Next TIFF' then Result := 'TIFF weiter'
    else if S = 'Visually compare PDFs' then Result := 'PDFs visuell vergleichen'
    else if S = 'Insert text' then Result := 'Text einfügen'
    else if S = 'Highlight text' then Result := 'Text hervorheben'
    else if S = 'Add comment' then Result := 'Kommentar hinzufügen'
    else if S = 'Manage comments' then Result := 'Kommentare verwalten'
    else if S = 'Undo' then Result := 'Rückgängig'
    else if S = 'Redo' then Result := 'Wiederholen'
    else if S = 'Freehand' then Result := 'Freihand'
    else if S = 'Line' then Result := 'Linie'
    else if S = 'Rectangle' then Result := 'Rechteck'
    else if S = 'Ellipse' then Result := 'Ellipse'
    else if S = 'Line width...' then Result := 'Strichstärke...'
    else if S = 'Color...' then Result := 'Farbe...'
    else if (S = 'Preview redaction') or (S = 'Preview' + #13#10 + 'redaction') or (S = 'Schwärzung' + #13#10 + '(Vorschau)') then Result := 'Schwärzen (optisch)'
    else if S = 'Font...' then Result := 'Schriftart...'
    else if S = 'Font size...' then Result := 'Schriftgröße...'
    else if S = 'Text color...' then Result := 'Textfarbe...'
    else if S = 'Insert image' then Result := 'Bild einfügen'
    else if S = 'Add signature' then Result := 'Unterschrift hinzufügen'
    else if S = 'Add hyperlink' then Result := 'Hyperlink hinzufügen'
    else if S = 'Manage hyperlinks' then Result := 'Hyperlinks verwalten...'
    else if S = 'Text watermark' then Result := 'Textwasserzeichen'
    else if S = 'Image watermark' then Result := 'Bildwasserzeichen'
    else if S = 'Delete page' then Result := 'Seite löschen'
    else if S = 'Rotate page 90° right' then Result := 'Seite 90° nach rechts'
    else if S = 'Rotate page 90° left' then Result := 'Seite 90° nach links'
    else if S = 'Insert PDF before...' then Result := 'PDF davor einfügen...'
    else if S = 'Insert PDF after...' then Result := 'PDF danach einfügen...'
    else if S = 'Extract page' then Result := 'Seite extrahieren'
    else if S = 'Document properties' then Result := 'Dokumenteigenschaften'
    else if S = 'PDF attachments' then Result := 'PDF-Anlagen'
    else if S = 'Measure' then Result := 'Messen'
    else if (S = 'Mark for redaction') or (S = 'Mark for' + #13#10 + 'redaction') or (S = 'Zum Schwärzen' + #13#10 + 'markieren') then Result := 'Schwärzen'
    else if (S = 'Apply redaction permanently...') or (S = 'Apply' + #13#10 + 'redaction') or (S = 'Endgültig' + #13#10 + 'schwärzen') then Result := 'Endgültig schwärzen...'
    else if S = 'Scale...' then Result := 'Maßstab...'
    else if S = 'Measurement color...' then Result := 'Messfarbe...'
    else if S = 'Measurement report...' then Result := 'Messbericht...'
    else if S = 'mm' then Result := 'mm'
    else if S = 'cm' then Result := 'cm'
    else if S = 'Inch' then Result := 'Zoll'
    else if S = 'Show tab previews' then Result := 'Registerkartenvorschau anzeigen'
    else if S = 'Standard' then Result := 'Standard'
    else if S = 'Modern Light' then Result := 'Modern Hell'
    else if S = 'Classic Blue' then Result := 'Klassisch Blau'
    else if S = 'Classic Gray' then Result := 'Klassisch Grau'
    else if S = 'Ice Gray' then Result := 'Eisgrau'
    else if S = 'German' then Result := 'Deutsch'
    else if S = 'English' then Result := 'English'
    else if S = 'Check for updates' then Result := 'Nach Updates suchen...'
    else if S = 'Check weekly' then Result := 'Wöchentlich prüfen'
    else if S = 'Feature overview' then Result := 'Funktionsübersicht'
    else if S = 'Feature overview (F1)' then Result := 'Funktionsübersicht (F1)'
    else if S = 'About FreePDF64' then Result := 'Über FreePDF64'
    else if S = 'Home' then Result := 'Home'
    else if S = 'Open PDFs and images...' then Result := 'PDFs und Bilder öffnen...'
    else if S = 'Reload PDF (discard changes)' then Result := 'PDF neu laden (Änderungen verwerfen)'
    else if S = 'Save encrypted...' then Result := 'Verschlüsselt speichern...'
    else if S = 'Reduce PDF size...' then Result := 'PDF-Dateigröße reduzieren...'
    else if S = 'Save PDF as...' then Result := 'PDF speichern unter...'
    else if S = 'Save changes directly to the open PDF (Ctrl+S).' then
      Result := 'Änderungen direkt in der geöffneten PDF speichern (Strg+S).'
    else if S = 'Export pages as images...' then Result := 'Seiten als Bilder exportieren...'
    else if S = 'Export pages as text...' then Result := 'Seiten als Text exportieren...'
    else if S = 'Extract PDF images...' then Result := 'PDF-Bilder extrahieren...'
    else if S = 'Merge PDFs...' then Result := 'PDFs zusammenführen...'
    else if S = 'Exit' then Result := 'Beenden'
    else if S = 'Enable / disable tab previews' then Result := 'Registerkartenvorschau anzeigen'
    else if S = 'Preview when hovering over a PDF tab' then Result := 'Vorschau beim Überfahren einer PDF-Registerkarte'
    else if S = 'Collapse / expand Ribbon' then Result := 'Ribbon ein-/ausklappen'
    else if S = 'Scroll Ribbon groups left' then Result := 'Ribbon-Gruppen nach links'
    else if S = 'Scroll Ribbon groups right' then Result := 'Ribbon-Gruppen nach rechts'
    else if S = 'Enter page number and press Enter' then Result := 'Seitennummer eingeben und Enter drücken'
    else if S = 'Select zoom mode' then Result := 'Zoommodus auswählen'
    else if S = 'Measurement' then Result := 'Messung'
    else if S = 'Redaction' then Result := 'Schwärzung'
    else if S = 'Switch to single-page view' then Result := 'Zur Einzelansicht wechseln'
    else if S = 'Switch to two-page view' then Result := 'Zur Doppelansicht wechseln'
    else if S = 'Switch to continuous view' then Result := 'Zur durchgehenden Ansicht wechseln'
    else if S = 'Switch to page-by-page view' then Result := 'Zur seitenweisen Ansicht wechseln'
    else if S = 'Hand tool: off' then Result := 'Handwerkzeug ausschalten'
    else if S = 'Move PDF page with the mouse' then Result := 'PDF-Seite mit der Maus verschieben'
    else if S = 'Hand: on' then Result := 'Hand: Ein'
    else if S = 'Page width' then Result := 'Seitenbreite'
    else if S = 'Full page' then Result := 'Ganze Seite'
    else if S = 'Original size (100 %)' then Result := 'Originalgröße (100 %)'
    else if S = 'Custom' then Result := 'Benutzerdefiniert'
    else if S = 'Page %d of %d' then Result := '%d von %d'
    else if S = 'Page – of –' then Result := 'Seite – von –';
  end;
end;

function RibbonText(const German: string): string;
begin
  Result := German;
  if German = 'Hand-Werkzeug' then
    Result := 'Handwerkzeug'
  else if German = 'Hand-Werkzeug ausschalten' then
    Result := 'Handwerkzeug ausschalten';
  if SameText(PDFLanguage, 'en') then
  begin
    // Zentrale Zuordnung, damit Registerkarten, Gruppen, Befehle und Hinweise
    // im gesamten Ribbon dieselben englischen Begriffe verwenden.
    if German = 'Favoriten' then Result := 'Favorites'
    else if German = 'Datei' then Result := 'File'
    else if German = 'Kommentar' then Result := 'Comment'
    else if German = 'Ausfüllen' then Result := 'Fill'
    else if German = 'Seite' then Result := 'Page'
    else if German = 'Schützen' then Result := 'Redaction'
    else if German = 'Verknüpfungen' then Result := 'Links'
    else if German = 'Anlagen' then Result := 'Attachments'
    else if German = 'Unterschriften' then Result := 'Signatures'
    else if German = 'Verwaltung' then Result := 'Management'
    else if German = 'Kommentare' then Result := 'Comments'
    else if German = 'Formulare' then Result := 'Forms'
    else if German = 'Formularnavigation' then Result := 'Form navigation'
    else if German = 'Formularprüfung' then Result := 'Form validation'
    else if German = 'Vorheriges Feld' then Result := 'Previous field'
    else if German = 'Nächstes Feld' then Result := 'Next field'
    else if German = 'Pflichtfelder prüfen' then Result := 'Check required fields'
    else if German = 'Seitenverwaltung' then Result := 'Organize pages'
    else if German = 'Schutz' then Result := 'Protection'
    else if German = 'Export' then Result := 'Export'
    else if German = 'Ansicht' then Result := 'View'
    else if German = 'Bearbeiten' then Result := 'Edit'
    else if German = 'Objekte' then Result := 'Objects'
    else if German = 'PDF-Objekte' then Result := 'PDF objects'
    else if German = 'Hilfe' then Result := 'Help'
    else if German = 'Anzeigen' then Result := 'Display'
    else if German = 'Seiten' then Result := 'Pages'
    else if German = 'Lesezeichen' then Result := 'Bookmarks'
    else if German = 'Bilder' then Result := 'Graphics'
    else if German = 'Vergleichen' then Result := 'Compare'
    else if German = 'Anmerkungen' then Result := 'Annotations'
    else if German = 'Änderungen' then Result := 'Changes'
    else if German = 'Zeichnen' then Result := 'Drawing'
    else if German = 'Zeichenoptionen' then Result := 'Drawing options'
    else if German = 'Schrift' then Result := 'Font'
    else if German = 'Wasserzeichen' then Result := 'Watermarks'
    else if German = 'Dokument' then Result := 'Document'
    else if German = 'Prüfen' then Result := 'Redaction'
    else if German = 'Schwärzung' then Result := 'Redaction'
    else if German = 'Messung' then Result := 'Measurement'
    else if German = 'Einheiten' then Result := 'Units'
    else if German = 'Registerkarten' then Result := 'Tabs'
    else if German = 'Design' then Result := 'Theme'
    else if German = 'Sprache / Language' then Result := 'Language'
    else if German = 'Nach Updates suchen...' then Result := 'Check for updates'
    else if German = 'Wöchentlich prüfen' then Result := 'Check weekly'
    else if German = 'Information' then Result := 'Information'
    else if German = 'Arbeitsbereiche' then Result := 'Workspaces'
    else if German = 'Suche' then Result := 'Search'
    else if German = 'Speichern / Export' then Result := 'Save / Export'
    else if German = 'Programm' then Result := 'Program'
    else if German = 'Öffnen' then Result := 'Open'
    else if German = 'Speichern' then Result := 'Save'
    else if German = 'Senden' then Result := 'Send'
    else if German = 'Per E-Mail senden...' then Result := 'Send by email...'
    else if German = 'Drucken' then Result := 'Print'
    else if German = 'Arbeitsbereiche verwalten' then Result := 'Manage workspaces'
    else if German = 'Arbeitsbereich speichern' then Result := 'Save workspace'
    else if German = 'PDF durchsuchen' then Result := 'Search PDF'
    else if German = 'Alle PDFs durchsuchen' then Result := 'Search all PDFs'
    else if German = 'Miniaturen' then Result := 'Thumbnails'
    else if German = 'Seite anpassen' then Result := 'Fit page'
    else if German = 'Doppelansicht' then Result := 'Two-page view'
    else if German = 'Einzelansicht' then Result := 'Single page'
    else if German = 'Seitenweise' then Result := 'Single page scrolling'
    else if German = 'Durchgehend' then Result := 'Continuous'
    else if (German = 'Handwerkzeug') or (German = 'Hand-Werkzeug') then Result := 'Hand tool'
    else if German = 'Vorherige Seite' then Result := 'Previous page'
    else if German = 'Nächste Seite' then Result := 'Next page'
    else if German = 'Standardansicht' then Result := 'Default view'
    else if German = 'Standardlayout' then Result := 'Default layout'
    else if German = 'Standardseitenanzeige' then Result := 'Default page display'
    else if German = 'Automatisch' then Result := 'Automatic'
    else if German = 'Standardvergrößerung' then Result := 'Default zoom'
    else if German = 'Seitenhöhe' then Result := 'Page height'
    else if German = 'Letzte Vergrößerung' then Result := 'Last zoom'
    else if German = 'Bild vergrößern' then Result := 'Zoom in'
    else if German = 'Bild verkleinern' then Result := 'Zoom out'
    else if German = 'Ganzes Bild' then Result := 'Whole image'
    else if German = 'Bild rechts drehen' then Result := 'Rotate right'
    else if German = 'Bild links drehen' then Result := 'Rotate left'
    else if German = 'Bildbreite' then Result := 'Fit width'
    else if German = 'Originalgröße' then Result := 'Original size'
    else if German = 'Bild speichern' then Result := 'Save image'
    else if German = 'Bild drucken' then Result := 'Print image'
    else if German = 'TIFF zurück' then Result := 'Prev. TIFF'
    else if German = 'TIFF weiter' then Result := 'Next TIFF'
    else if German = 'PDFs visuell vergleichen' then Result := 'Visually compare PDFs'
    else if German = 'Text einfügen' then Result := 'Insert text'
    else if German = 'Text hervorheben' then Result := 'Highlight text'
    else if German = 'Kommentar hinzufügen' then Result := 'Add comment'
    else if German = 'Kommentare verwalten' then Result := 'Manage comments'
    else if German = 'Rückgängig' then Result := 'Undo'
    else if German = 'Wiederholen' then Result := 'Redo'
    else if German = 'Freihand' then Result := 'Freehand'
    else if German = 'Linie' then Result := 'Line'
    else if German = 'Rechteck' then Result := 'Rectangle'
    else if German = 'Ellipse' then Result := 'Ellipse'
    else if German = 'Strichstärke...' then Result := 'Line width...'
    else if German = 'Farbe...' then Result := 'Color...'
    else if German = 'Schwärzen (optisch)' then Result := 'Preview redaction'
    else if German = 'Schriftart...' then Result := 'Font...'
    else if German = 'Schriftgröße...' then Result := 'Font size...'
    else if German = 'Fett' then Result := 'Bold'
    else if German = 'Kursiv' then Result := 'Italic'
    else if German = 'Unterstrichen' then Result := 'Underline'
    else if German = 'Textfarbe...' then Result := 'Text color...'
    else if German = 'Bild einfügen' then Result := 'Insert image'
    else if German = 'Unterschrift hinzufügen' then Result := 'Add signature'
    else if German = 'Hyperlink hinzufügen' then Result := 'Add hyperlink'
    else if German = 'Hyperlinks verwalten...' then Result := 'Manage hyperlinks'
    else if German = 'Textwasserzeichen' then Result := 'Text watermark'
    else if German = 'Bildwasserzeichen' then Result := 'Image watermark'
    else if German = 'Seite löschen' then Result := 'Delete page'
    else if German = 'Seite 90° nach rechts' then Result := 'Rotate page 90° right'
    else if German = 'Seite 90° nach links' then Result := 'Rotate page 90° left'
    else if German = 'PDF davor einfügen...' then Result := 'Insert PDF before...'
    else if German = 'PDF danach einfügen...' then Result := 'Insert PDF after...'
    else if German = 'Seite extrahieren' then Result := 'Extract page'
    else if German = 'Dokumenteigenschaften' then Result := 'Document properties'
    else if German = 'PDF-Anlagen' then Result := 'PDF attachments'
    else if German = 'Messen' then Result := 'Measure'
    else if German = 'Schwärzen' then Result := 'Mark for redaction'
    else if German = 'Endgültig schwärzen...' then Result := 'Apply redaction permanently...'
    else if German = 'Maßstab...' then Result := 'Scale...'
    else if German = 'Messfarbe...' then Result := 'Measurement color...'
    else if German = 'Messbericht...' then Result := 'Measurement report...'
    else if German = 'Zoll' then Result := 'Inch'
    else if German = 'Registerkartenvorschau anzeigen' then Result := 'Show tab previews'
    else if German = 'Vorschau beim Überfahren einer PDF-Registerkarte' then Result := 'Preview when hovering over a PDF tab'
    else if German = 'Standard' then Result := 'Standard'
    else if German = 'Modern Hell' then Result := 'Modern Light'
    else if German = 'Klassisch Blau' then Result := 'Classic Blue'
    else if German = 'Klassisch Grau' then Result := 'Classic Gray'
    else if German = 'Eisgrau' then Result := 'Ice Gray'
    else if German = 'Deutsch' then Result := 'German'
    else if German = 'English' then Result := 'English'
    else if German = 'Funktionsübersicht' then Result := 'Feature overview'
    else if German = 'Funktionsübersicht (F1)' then Result := 'Feature overview (F1)'
    else if German = 'Über FreePDF64' then Result := 'About FreePDF64'
    else if German = 'PDFs und Bilder öffnen...' then Result := 'Open PDFs and images...'
    else if German = 'PDF neu laden (Änderungen verwerfen)' then Result := 'Reload PDF (discard changes)'
    else if German = 'Verschlüsselt speichern...' then Result := 'Save encrypted...'
    else if German = 'PDF-Dateigröße reduzieren...' then Result := 'Reduce PDF size...'
    else if German = 'PDF speichern unter...' then Result := 'Save PDF as...'
    else if German = 'Änderungen direkt in der geöffneten PDF speichern (Strg+S).' then
      Result := 'Save changes directly to the open PDF (Ctrl+S).'
    else if German = 'Seiten als Bilder exportieren...' then Result := 'Export pages as images...'
    else if German = 'Seiten als Text exportieren...' then Result := 'Export pages as text...'
    else if German = 'PDF-Bilder extrahieren...' then Result := 'Extract PDF images...'
    else if German = 'PDFs zusammenführen...' then Result := 'Merge PDFs...'
    else if German = 'Allgemein' then Result := 'General'
    else if German = 'Optionen' then Result := 'Options'
    else if German = 'Mit Windows starten' then Result := 'Start with Windows'
    else if German = 'Sitzungswiederherstellung' then Result := 'Session restoration'
    else if German = 'Erneute Nachfrage' then Result := 'Ask again'
    else if German = 'Automatisch wiederherstellen' then Result := 'Restore automatically'
    else if German = 'Startseite ohne Nachfrage' then Result := 'Open home page without asking'
    else if German = 'Beim Start minimieren' then Result := 'Start minimized'
    else if German = 'Beim Schließen in den Infobereich' then Result := 'Minimize to notification area on close'
    else if German = 'PDFs verknüpfen...' then Result := 'Associate PDFs...'
    else if German = 'PDF-Dateien mit dem FreePDF64-Viewer verknüpfen...' then Result := 'Associate PDF files with FreePDF64 Viewer...'
    else if German = 'Beenden' then Result := 'Exit'
    else if German = 'Home' then Result := 'Home'
    else if German = 'Zur Einzelansicht wechseln' then Result := 'Switch to single-page view'
    else if German = 'Zur Doppelansicht wechseln' then Result := 'Switch to two-page view'
    else if German = 'Zur durchgehenden Ansicht wechseln' then Result := 'Switch to continuous view'
    else if German = 'Zur seitenweisen Ansicht wechseln' then Result := 'Switch to page-by-page view'
    else if (German = 'Handwerkzeug ausschalten') or (German = 'Hand-Werkzeug ausschalten') then Result := 'Turn off hand tool'
    else if German = 'PDF-Seite mit der Maus verschieben' then Result := 'Move PDF page with the mouse'
    else if German = 'Hand: Ein' then Result := 'Hand: On'
    else if German = 'Zoommodus auswählen' then Result := 'Select zoom mode'
    else if German = 'Seitennummer eingeben und Enter drücken' then Result := 'Enter page number and press Enter'
    else if German = 'Ribbon ein-/ausklappen' then Result := 'Collapse / expand Ribbon'
    else if German = 'Ribbon-Gruppen nach links' then Result := 'Scroll Ribbon groups left'
    else if German = 'Ribbon-Gruppen nach rechts' then Result := 'Scroll Ribbon groups right'
    else if German = 'Seitenbreite' then Result := 'Page width'
    else if German = 'Ganze Seite' then Result := 'Full page'
    else if German = 'Originalgröße (100 %)' then Result := 'Original size (100 %)'
    else if German = 'Benutzerdefiniert' then Result := 'Custom';
  end;
end;

constructor TRibbonSpeedButton.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FIcon := Vcl.Graphics.TBitmap.Create;
end;

destructor TRibbonSpeedButton.Destroy;
begin
  FIcon.Free;
  inherited Destroy;
end;

procedure TRibbonSpeedButton.SetRibbonIcon(const AFileName: string);
begin
  FIcon.SetSize(0, 0);
  if LoadEmbeddedRibbonBitmap(FIcon, AFileName) or
    ((AFileName <> '') and FileExists(AFileName)) then
  begin
    if FIcon.Empty then FIcon.LoadFromFile(AFileName);
    FIcon.TransparentMode := tmFixed;
    FIcon.TransparentColor := clFuchsia;
    FIcon.Transparent := True;
  end;
  Invalidate;
end;

// Vier PDF-Ansichtsmodi als klare einfarbige Seitensymbole zeichnen.
// Symbole werden im Speicher erzeugt. Ein externer RibbonIconsTabler-Ordner
// oder zusätzlicher Ressourcen-Build ist nicht erforderlich.
procedure DrawFeedbackGlyph(B: Vcl.Graphics.TBitmap; AId: Integer; Ink: TColor);
  procedure L(X1,Y1,X2,Y2: Integer);
  begin B.Canvas.MoveTo(X1,Y1); B.Canvas.LineTo(X2,Y2); end;
  procedure R(X1,Y1,X2,Y2: Integer);
  begin B.Canvas.Rectangle(X1,Y1,X2,Y2); end;
begin
  B.PixelFormat := pf24bit;
  B.SetSize(24,24);
  B.Canvas.Brush.Color := clFuchsia;
  B.Canvas.FillRect(Rect(0,0,24,24));
  B.Canvas.Brush.Style := bsClear;
  B.Canvas.Pen.Color := Ink;
  B.Canvas.Pen.Width := 2;
  case AId of
    217: begin
      B.Canvas.Polyline([Point(5,12),Point(3,10),Point(5,8),Point(9,12),Point(9,3),Point(12,3),Point(12,10),Point(14,2),Point(16,3),Point(16,10),Point(18,5),Point(20,6),Point(20,15),Point(17,21),Point(9,21),Point(5,12)]);
    end;
    1217: begin
      B.Canvas.Polyline([Point(5,13),Point(3,10),Point(5,8),Point(8,10),Point(8,6),Point(11,5),Point(13,7),Point(15,5),Point(18,7),Point(20,9),Point(20,15),Point(17,21),Point(9,21),Point(5,13)]);
      L(11,7,11,12); L(15,7,15,12); L(18,9,18,13);
    end;
    226: begin R(3,3,21,21); L(7,16,17,16); end;
    227: begin R(3,4,21,20); L(3,15,21,15); L(15,18,18,18); end;
    137: begin R(4,16,20,21); B.Canvas.RoundRect(8,3,16,16,4,4); L(3,13,21,13); end;
    233: begin L(3,6,21,6); L(8,3,16,3); R(6,6,18,21); L(10,9,10,18); L(14,9,14,18); end;
    135,177: begin B.Canvas.RoundRect(2,7,13,15,5,5); B.Canvas.RoundRect(11,7,22,15,5,5); if AId=135 then begin L(12,16,12,23); L(8,19,16,19); end else begin L(4,19,20,19); L(4,22,16,22); end; end;
    181,182,183: begin
      L(3,12,21,12);
      L(3,12,8,7); L(3,12,8,17);
      L(21,12,16,7); L(21,12,16,17);
    end;
    184: begin B.Canvas.Ellipse(2,6,22,18); B.Canvas.Ellipse(9,9,15,15); end;
    146: begin R(3,5,21,19); L(5,17,19,7); L(5,12,12,7); end;
    261: begin
      B.Canvas.Ellipse(3,3,21,21);
      B.Canvas.Polyline([Point(12,6),Point(12,12),Point(16,14)]);
    end;
  end;
  B.Canvas.Brush.Style := bsSolid;
  B.TransparentMode := tmFixed;
  B.TransparentColor := clFuchsia;
  B.Transparent := True;
end;

procedure TRibbonSpeedButton.SetViewModeIcon(AMode: Integer; AColor: TColor);
var
  B: Vcl.Graphics.TBitmap;
  Ink: TColor;
  procedure PageRect(X1, Y1, X2, Y2: Integer);
  begin
    B.Canvas.Rectangle(X1, Y1, X2, Y2);
  end;
begin
  B := FIcon;
  B.PixelFormat := pf24bit;
  B.SetSize(24, 24);
  B.Canvas.Brush.Color := clFuchsia;
  B.Canvas.FillRect(Rect(0, 0, 24, 24));
  Ink := AColor;
  if not Enabled then Ink := clGrayText;
  B.Canvas.Pen.Color := Ink;
  B.Canvas.Pen.Width := 2;
  B.Canvas.Brush.Style := bsClear;
  if AMode >= 100 then
  begin
    DrawFeedbackGlyph(B, AMode, Ink);
    Invalidate;
    Exit;
  end;
  case AMode of
    1: begin // one PDF page
      PageRect(7, 3, 18, 21);
    end;
    2: begin // two PDF pages side by side
      PageRect(2, 4, 12, 20);
      PageRect(13, 4, 23, 20);
    end;
    3: begin // Seitenweise: ein Blatt mit Seitengrenzen
      PageRect(5, 3, 20, 21);
      B.Canvas.MoveTo(9, 8); B.Canvas.LineTo(16, 8);
      B.Canvas.MoveTo(9, 12); B.Canvas.LineTo(16, 12);
    end;
    4: begin // continuous: three distinct sheets stacked vertically
      PageRect(5, 2, 20, 8);
      PageRect(5, 9, 20, 15);
      PageRect(5, 16, 20, 22);
    end;
  end;
  B.Canvas.Brush.Style := bsSolid;
  B.TransparentMode := tmFixed;
  B.TransparentColor := clFuchsia;
  B.Transparent := True;
  Invalidate;
end;

procedure TRibbonSpeedButton.SetOrangeActive(Value: Boolean);
begin
  if FOrangeActive = Value then Exit;
  FOrangeActive := Value;
  Invalidate;
end;

procedure TRibbonSpeedButton.SetUnitSelected(Value: Boolean);
begin
  if FUnitSelected = Value then Exit;
  FUnitSelected := Value;
  Invalidate;
end;

procedure TRibbonSpeedButton.Paint;
var
  X, Y, IconW, IconH, MaxIcon, AvailableH, PPI: Integer;
begin
  inherited Paint;
  if FUnitSelected and Enabled then
  begin
    Canvas.Pen.Color := RGB(35, 112, 190);
    Canvas.Pen.Width := 2;
    Canvas.Brush.Style := bsClear;
    Canvas.RoundRect(1, 1, Width - 1, Height - 1, 6, 6);
    Canvas.Brush.Style := bsSolid;
  end;
  if FOrangeActive and Enabled then
  begin
    Canvas.Pen.Color := RGB(240, 129, 20);
    Canvas.Pen.Width := 2;
    Canvas.Brush.Style := bsClear;
    Canvas.RoundRect(1, 1, Width - 1, Height - 1, 6, 6);
    Canvas.Brush.Style := bsSolid;
  end;
  if (FIcon = nil) or FIcon.Empty then Exit;

  // Das Ribbon verwendet bei jeder Monitor-DPI die ursprünglichen Symbolgrößen
  // von 32 bzw. 24 Pixeln. Bitmap-Abmessungen nicht mit CurrentPPI skalieren:
  // Die VCL hat Schaltfläche und Textlayout bereits skaliert.
  // Erneute Skalierung führte unter 4K zur Überdeckung der Beschriftungen.
  PPI := 96;
  if Parent <> nil then PPI := Parent.CurrentPPI;
  if Layout = blGlyphTop then
  begin
    MaxIcon := 32;
    if PPI >= 192 then MaxIcon := 48;
  end
  else
  begin
    MaxIcon := 24;
    if PPI >= 192 then MaxIcon := 36;
  end;
  IconW := FIcon.Width;
  IconH := FIcon.Height;
  if PPI >= 192 then
  begin
    IconW := MulDiv(IconW, 3, 2);
    IconH := MulDiv(IconH, 3, 2);
  end;
  if (IconW > MaxIcon) or (IconH > MaxIcon) then
  begin
    if IconW >= IconH then
    begin
      IconH := Max(1, MulDiv(IconH, MaxIcon, IconW));
      IconW := MaxIcon;
    end
    else
    begin
      IconW := Max(1, MulDiv(IconW, MaxIcon, IconH));
      IconH := MaxIcon;
    end;
  end;
  if Layout = blGlyphTop then
    AvailableH := Max(1, Height div 2 - 8)
  else
    AvailableH := Max(1, Height - 4);
  if IconH > AvailableH then
  begin
    IconW := Max(1, MulDiv(IconW, AvailableH, IconH));
    IconH := AvailableH;
  end;

  if Layout = blGlyphTop then
  begin
    X := (Width - IconW) div 2;
    Y := Max(2, Min(7, Margin));
  end
  else
  begin
    X := Max(2, Min(7, Margin));
    Y := (Height - IconH) div 2;
  end;
  Winapi.Windows.TransparentBlt(Canvas.Handle, X, Y, IconW, IconH,
    FIcon.Canvas.Handle, 0, 0, FIcon.Width, FIcon.Height,
    ColorToRGB(clFuchsia));
end;

constructor TRibbonCollapseButton.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  Caption := '';
  FTextColor := clBlack;
  FSurfaceColor := clWhite;
  FExpanded := True;
end;

procedure TRibbonCollapseButton.SetExpanded(Value: Boolean);
begin
  if FExpanded = Value then Exit;
  FExpanded := Value;
  Invalidate;
end;

procedure TRibbonCollapseButton.SetPalette(ATextColor, ASurfaceColor: TColor);
begin
  FTextColor := ATextColor;
  FSurfaceColor := ASurfaceColor;
  Invalidate;
end;

procedure TRibbonCollapseButton.CMMouseEnter(var Message: TMessage);
begin
  inherited;
  FHovered := True;
  Invalidate;
end;

procedure TRibbonCollapseButton.CMMouseLeave(var Message: TMessage);
begin
  inherited;
  FHovered := False;
  Invalidate;
end;

procedure TRibbonCollapseButton.Paint;
var
  CX, CY, D, PPI: Integer;
begin
  // Der Pfeil verwendet dieselbe Flaechenfarbe wie die RibbonBar.
  // Nicht die Akzentfarbe der Registerkartenleiste verwenden!
  PPI := 96;
  if Parent <> nil then PPI := Parent.CurrentPPI;
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := FSurfaceColor;
  Canvas.FillRect(ClientRect);
  CX := Width div 2;
  CY := Height div 2;
  D := Max(4, MulDiv(5, PPI, 96));
  Canvas.Pen.Color := FTextColor;
  Canvas.Pen.Width := Max(2, MulDiv(2, PPI, 96));
  if FExpanded then
  begin
    Canvas.MoveTo(CX - D, CY + D div 2);
    Canvas.LineTo(CX, CY - D div 2);
    Canvas.LineTo(CX + D, CY + D div 2);
  end
  else
  begin
    Canvas.MoveTo(CX - D, CY - D div 2);
    Canvas.LineTo(CX, CY + D div 2);
    Canvas.LineTo(CX + D, CY - D div 2);
  end;
end;

constructor TFreePDFVCLRibbon.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  BevelOuter := bvNone;
  Align := alTop;
  Height := RB_TAB_HEIGHT + RB_GROUP_TOP + RB_GROUP_HEIGHT +
    RB_DIVIDER_HEIGHT + RB_BOTTOM_GAP;
  DoubleBuffered := True;
  FPages := TList.Create;
  FTabPanels := TList.Create;
  FIconImages := TVirtualImageList.Create(Self);
  FTabs := TPanel.Create(Self);
  FTabs.Parent := Self;
  FTabs.Align := alTop;
  FTabs.Height := RB_TAB_HEIGHT;
  // Klick auf den freien Bereich der Registerleiste klappt das Ribbon wie der Pfeil um.
  // Child tab panels retain their own click handlers.
  FTabs.OnClick := CollapseClick;
  FCollapseButton := TRibbonCollapseButton.Create(Self);
  FCollapseButton.Parent := FTabs;
  FCollapseButton.Hint := RibbonText('Ribbon ein-/ausklappen');
  FCollapseButton.ShowHint := True;
  FCollapseButton.Align := alRight;
  FCollapseButton.Width := 32;
  FCollapseButton.OnClick := CollapseClick;
  FTabs.BevelOuter := bvNone;
  FTabs.DoubleBuffered := True;
  // Feine horizontale Trennlinie zwischen Ribbon und Dokument bzw. Startseite.
  FBottomDivider := TBevel.Create(Self);
  FBottomDivider.Parent := Self;
  FBottomDivider.Align := alBottom;
  FBottomDivider.Shape := bsBottomLine;
  FBottomDivider.Height := RB_DIVIDER_HEIGHT;
  FContent := TPanel.Create(Self);
  FContent.Parent := Self;
  FContent.Align := alClient;
  FContent.BevelOuter := bvNone;
  FContent.DoubleBuffered := True;
  FScrollBack := TButton.Create(Self);
  FScrollBack.Parent := FContent;
  FScrollBack.Caption := '<';
  FScrollBack.Visible := False;
  FScrollBack.Hint := RibbonText('Ribbon-Gruppen nach links');
  FScrollBack.ShowHint := True;
  FScrollBack.OnClick := nil;
  FScrollForward := TButton.Create(Self);
  FScrollForward.Parent := FContent;
  FScrollForward.Caption := '»';
  FScrollForward.Hint := 'Weitere Befehle / More commands';
  FScrollForward.ShowHint := True;
  FScrollForward.OnClick := ShowOverflow;
  FOverflowMenu := TPopupMenu.Create(Self);
  FDesignMenu := TPopupMenu.Create(Self);
  FBookmarkMenu := TPopupMenu.Create(Self);
  FDesignMenu.OwnerDraw := True;
  FSelectedDesign := 153;
  FOverflowImages := TImageList.Create(Self);
  FOverflowImages.ColorDepth := cd24Bit;
  FOverflowImages.Masked := True;
  FOverflowImages.Width := 16;
  FOverflowImages.Height := 16;
  FOverflowMenu.Images := FOverflowImages;
  FFavorites := TStringList.Create;
  FFavoriteMenu := TPopupMenu.Create(Self);
  BuildRibbon;
  AddTab('Favoriten');
  BuildCommandIndex;
  LoadFavorites;
  RebuildFavorites;
  LayoutGroups;
  // Datei bleibt die einzige Datei-Registerkarte; Optionen bilden darin eine Gruppe.
  TPanel(FTabPanels[6]).Left := 4;
  TPanel(FTabPanels[11]).Left := TPanel(FTabPanels[6]).Left + TPanel(FTabPanels[6]).Width + 2;
  TPanel(FTabPanels[0]).Left := TPanel(FTabPanels[11]).Left + TPanel(FTabPanels[11]).Width + 2;
  TPanel(FTabPanels[1]).Left := TPanel(FTabPanels[0]).Left + TPanel(FTabPanels[0]).Width + 2;
  TPanel(FTabPanels[7]).Left := TPanel(FTabPanels[1]).Left + TPanel(FTabPanels[1]).Width + 2;
  TPanel(FTabPanels[2]).Left := TPanel(FTabPanels[7]).Left + TPanel(FTabPanels[7]).Width + 2;
  TPanel(FTabPanels[9]).Left := TPanel(FTabPanels[2]).Left + TPanel(FTabPanels[2]).Width + 2;
  TPanel(FTabPanels[8]).Left := TPanel(FTabPanels[9]).Left + TPanel(FTabPanels[9]).Width + 2;
  TPanel(FTabPanels[3]).Left := TPanel(FTabPanels[8]).Left + TPanel(FTabPanels[8]).Width + 2;
  TPanel(FTabPanels[4]).Left := TPanel(FTabPanels[3]).Left + TPanel(FTabPanels[3]).Width + 2;
  TPanel(FTabPanels[10]).Left := TPanel(FTabPanels[4]).Left + TPanel(FTabPanels[4]).Width + 2;
  TPanel(FTabPanels[5]).Left := TPanel(FTabPanels[10]).Left + TPanel(FTabPanels[10]).Width + 2;
  ApplyPalette(clWhite, clWindowText, TColor($00F1E8E1));
  if FFavoriteDefault then ShowTab(11) else ShowTab(0);
  FCollapseButton.BringToFront;
  FPageStatusTimer := TTimer.Create(Self);
  FPageStatusTimer.Interval := 150;
  FPageStatusTimer.OnTimer := PageStatusTick;
  CaptureBaseRibbonGeometry;
  FLayoutReady := True;
  // Breite erst ermitteln, wenn das Ribbon ein Elternelement und Handle besitzt.
  UpdateGroupViewport;
end;


// Die beim Erstellen festgelegten Grundmaße der unveraenderlichen
// Registerkarten speichern. Favoriten werden beim Profilwechsel neu aufgebaut,
// damit es keine veralteten Zeiger auf geloeschte Favoriten-Controls gibt.
procedure TFreePDFVCLRibbon.CaptureBaseRibbonGeometry;
var I, J, K: Integer; Page, Group: TWinControl;
begin
  FBaseRibbonBounds := TDictionary<TControl, TRect>.Create;
  FBaseRibbonBounds.Add(FTabs, FTabs.BoundsRect);
  FBaseRibbonBounds.Add(FCollapseButton, FCollapseButton.BoundsRect);
  FBaseRibbonBounds.Add(FBottomDivider, FBottomDivider.BoundsRect);
  for I := 0 to FTabPanels.Count - 1 do
    FBaseRibbonBounds.Add(TControl(FTabPanels[I]), TControl(FTabPanels[I]).BoundsRect);
  for I := 0 to FPages.Count - 1 do
  begin
    if I = 11 then Continue; // Favoriten sind dynamisch.
    Page := TWinControl(FPages[I]);
    for J := 0 to Page.ControlCount - 1 do
      if Page.Controls[J] is TPanel then
      begin
        Group := TWinControl(Page.Controls[J]);
        FBaseRibbonBounds.Add(Group, Group.BoundsRect);
        for K := 0 to Group.ControlCount - 1 do
          FBaseRibbonBounds.Add(Group.Controls[K], Group.Controls[K].BoundsRect);
      end;
  end;
end;

procedure TFreePDFVCLRibbon.RestoreBaseRibbonGeometry;
const TabOrder: array[0..11] of Integer = (6,11,0,1,7,2,9,8,3,4,10,5);
var I, J, K, X: Integer; Page, Group: TWinControl; TP: TPanel;
  procedure Restore(C: TControl);
  var R: TRect;
  begin
    if FBaseRibbonBounds.TryGetValue(C, R) then
      C.SetBounds(R.Left, R.Top, R.Right - R.Left, R.Bottom - R.Top);
  end;
begin
  if FBaseRibbonBounds = nil then Exit;
  FFourKGeometryApplied := False;
  FWQHDGeometryApplied := False;
  DisableAlign;
  try
    Restore(FTabs);
    Restore(FBottomDivider);
    FTabs.DisableAlign;
    try
      Restore(FCollapseButton);
      for I := 0 to FTabPanels.Count - 1 do Restore(TControl(FTabPanels[I]));
      if FTabPanels.Count = Length(TabOrder) then
      begin
        X := 4;
        for I := Low(TabOrder) to High(TabOrder) do
        begin
          TP := TPanel(FTabPanels[TabOrder[I]]);
          if (TP.ControlCount > 0) and (TP.Controls[0] is TLabel) then
            TP.Width := Max(64, Length(TLabel(TP.Controls[0]).Caption) * 7 + 18);
          TP.Left := X;
          Inc(X, TP.Width + 2);
        end;
      end;
    finally FTabs.EnableAlign; end;
    for I := 0 to FPages.Count - 1 do
    begin
      if I = 11 then Continue;
      Page := TWinControl(FPages[I]);
      for J := 0 to Page.ControlCount - 1 do
        if Page.Controls[J] is TPanel then
        begin
          Group := TWinControl(Page.Controls[J]);
          Group.DisableAlign;
          try
            Restore(Group);
            for K := 0 to Group.ControlCount - 1 do Restore(Group.Controls[K]);
          finally Group.EnableAlign; end;
        end;
    end;
    if FCollapsed then Height := FTabs.Height else Height := ExpandedRibbonHeight;
    RebuildFavorites;
  finally EnableAlign; end;
end;

procedure TFreePDFVCLRibbon.ApplyWQHDGeometry;
var I, J, K, Bottom: Integer; Page, Group: TWinControl; C: TControl;
begin
  FWQHDGeometryApplied := True;
  FWQHDGroupHeight := RB_WQHD_GROUP_MIN_HEIGHT;
  FWQHDCaptionHeight := RB_GROUP_CAPTION_HEIGHT;
  Bottom := 0;
  DisableAlign;
  try
    FTabs.DisableAlign;
    try
      FTabs.Height := RB_WQHD_TAB_HEIGHT;
      for I := 0 to FTabPanels.Count - 1 do
        with TControl(FTabPanels[I]) do
          SetBounds(Left, 1, Width, RB_WQHD_TAB_HEIGHT - 1);
    finally FTabs.EnableAlign; end;
    // Befehlsrechtecke behalten Breite und Hoehe; nur den leeren oberen
    // Rand entfernen. Auch native Combobox- und Edit-Hoehen einrechnen.
    for I := 0 to FPages.Count - 1 do
    begin
      Page := TWinControl(FPages[I]);
      for J := 0 to Page.ControlCount - 1 do
        if Page.Controls[J] is TPanel then
        begin
          Group := TWinControl(Page.Controls[J]);
          for K := 0 to Group.ControlCount - 1 do
          begin
            C := Group.Controls[K];
            if C is TBevel then Continue;
            if (C is TLabel) and (TLabel(C).Align = alBottom) then
              FWQHDCaptionHeight := Max(FWQHDCaptionHeight, C.Height)
            else
            begin
              C.Top := Max(0, C.Top - (RB_ROW_TOP - RB_WQHD_ROW_TOP));
              Bottom := Max(Bottom, C.Top + C.Height);
            end;
          end;
        end;
    end;
    // Eine gemeinsame Gruppenhoehe fuer alle Registerkarten und Favoriten;
    // Beschriftungen, Linientrenner und die dritte Zeile bleiben frei.
    FWQHDGroupHeight := Max(FWQHDGroupHeight, Bottom + FWQHDCaptionHeight + 1);
    for I := 0 to FPages.Count - 1 do
    begin
      Page := TWinControl(FPages[I]);
      for J := 0 to Page.ControlCount - 1 do
        if Page.Controls[J] is TPanel then
        begin
          Group := TWinControl(Page.Controls[J]);
          Group.DisableAlign;
          try
            Group.Top := RB_WQHD_GROUP_TOP;
            Group.Height := FWQHDGroupHeight;
            for K := 0 to Group.ControlCount - 1 do
              if (Group.Controls[K] is TLabel) and
                 (TLabel(Group.Controls[K]).Align = alBottom) then
                Group.Controls[K].Height := FWQHDCaptionHeight;
          finally Group.EnableAlign; end;
        end;
    end;
    if FCollapsed then Height := FTabs.Height else Height := ExpandedRibbonHeight;
  finally EnableAlign; end;
end;

// Das passende Profil waehlen; beim Monitorwechsel nicht eine schon
// komprimierte oder skalierte Geometrie erneut skalieren.
procedure TFreePDFVCLRibbon.ApplyFourKGeometry;
var PPI: Integer;
begin
  if FApplyingRibbonGeometry or not FLayoutReady or (Parent = nil) then Exit;
  PPI := Parent.CurrentPPI;
  if (PPI = RB_WQHD_PPI) and FWQHDGeometryApplied then Exit;
  if (PPI >= 192) and FFourKGeometryApplied then Exit;
  if (PPI <> RB_WQHD_PPI) and (PPI < 192) and
     not (FWQHDGeometryApplied or FFourKGeometryApplied) then Exit;
  FApplyingRibbonGeometry := True;
  try
    if FWQHDGeometryApplied or FFourKGeometryApplied then RestoreBaseRibbonGeometry;
    if PPI >= 192 then
      ApplyHighDpiGeometry
    else
    begin
      if PPI = RB_WQHD_PPI then ApplyWQHDGeometry;
      RefreshCommandIcons;
      FitRibbonWidths;
      UpdateGroupViewport;
    end;
  finally
    FApplyingRibbonGeometry := False;
  end;
end;

// Die ursprüngliche Ribbon-Geometrie ist für 96 DPI definiert. Unter 4K
// skaliert Windows die VCL-Schriften, aber nicht alle Koordinaten dynamischer Steuerelemente.
// Nur die Abmessungen einmal skalieren, sobald das Ribbon ein übergeordnetes Element hat.
// Font.Size unverändert lassen, damit Segoe UI mit 8 bzw. 9 pt erhalten bleibt.
procedure TFreePDFVCLRibbon.ApplyHighDpiGeometry;
var
  PPI, I, J, K: Integer;
  Page, Group: TWinControl;
  C: TControl;
  procedure ScaleBounds(AControl: TControl; VerticalPercent: Integer);
  begin
    // Breiten weiterhin mit der tatsächlichen Monitor-DPI skalieren.
    AControl.SetBounds(MulDiv(AControl.Left, PPI, 96),
      MulDiv(AControl.Top, VerticalPercent, 100),
      MulDiv(AControl.Width, PPI, 96),
      MulDiv(AControl.Height, VerticalPercent, 100));
  end;
begin
  if FFourKGeometryApplied or not FLayoutReady or (Parent = nil) then Exit;
  PPI := Parent.CurrentPPI;
  // Nur die bestaetigte 4K-Geometrie anwenden.
  if PPI < 192 then Exit;
  FFourKGeometryApplied := True;
  DisableAlign;
  try
    FTabs.DisableAlign;
    try
      FTabs.Height := MulDiv(FTabs.Height, RB_4K_TAB_SCALE, 100);
      FCollapseButton.Width := MulDiv(FCollapseButton.Width, PPI, 96);
      for I := 0 to FTabPanels.Count - 1 do
        ScaleBounds(TControl(FTabPanels[I]), RB_4K_TAB_SCALE);
    finally
      FTabs.EnableAlign;
    end;
    for I := 0 to FPages.Count - 1 do
    begin
      Page := TWinControl(FPages[I]);
      for J := 0 to Page.ControlCount - 1 do
        if Page.Controls[J] is TPanel then
        begin
          Group := TWinControl(Page.Controls[J]);
          Group.DisableAlign;
          try
            for K := 0 to Group.ControlCount - 1 do
            begin
              C := Group.Controls[K];
              if C is TBevel then Continue;
              if (C is TLabel) and (TLabel(C).Align = alBottom) then
                C.Height := MulDiv(RB_GROUP_CAPTION_HEIGHT, RB_4K_CAPTION_SCALE, 100)
              else
                ScaleBounds(C, RB_4K_CONTENT_SCALE);
            end;
            ScaleBounds(Group, RB_4K_CONTENT_SCALE);
          finally
            Group.EnableAlign;
          end;
        end;
    end;
    if FCollapsed then
      Height := FTabs.Height
    else
      Height := ExpandedRibbonHeight;
  finally
    EnableAlign;
  end;
  // Symbole nach Festlegung des übergeordneten Elements und seiner DPI neu zuweisen.
  RefreshCommandIcons;
  FitRibbonWidths;
  UpdateGroupViewport;
end;

function TFreePDFVCLRibbon.ExpandedRibbonHeight: Integer;
var GroupTop, GroupHeight: Integer;
begin
  if FWQHDGeometryApplied then
    Exit(FTabs.Height + RB_WQHD_GROUP_TOP + FWQHDGroupHeight +
      FBottomDivider.Height + RB_WQHD_BOTTOM_GAP);
  GroupTop := RB_GROUP_TOP;
  GroupHeight := RB_GROUP_HEIGHT;
  if FFourKGeometryApplied then
  begin
    GroupTop := MulDiv(GroupTop, RB_4K_CONTENT_SCALE, 100);
    GroupHeight := MulDiv(GroupHeight, RB_4K_CONTENT_SCALE, 100);
  end;
  // Dieselbe Höhe beim Start, Wiederaufklappen und DPI-Layout.
  Result := FTabs.Height + GroupTop + GroupHeight +
    FBottomDivider.Height + RB_BOTTOM_GAP;
end;

procedure TFreePDFVCLRibbon.PrepareInitialLayout;
begin
  if Parent = nil then Exit;
  HandleNeeded;
  ApplyFourKGeometry;
  if FMeasuredPPI <> Parent.CurrentPPI then FitRibbonWidths;
  UpdateGroupViewport;
end;

procedure TFreePDFVCLRibbon.Resize;
begin
  inherited Resize;
  if FMeasuringWidths or FChangingCollapseLayout or FApplyingRibbonGeometry then Exit;
  ApplyFourKGeometry;
  if FLayoutReady and (Parent <> nil) then
    if FMeasuredPPI <> Parent.CurrentPPI then FitRibbonWidths;
  UpdateGroupViewport;
end;

destructor TFreePDFVCLRibbon.Destroy;
var I: Integer;
begin
  FLayoutReady := False;
  FBaseRibbonBounds.Free;
  for I := Low(FDesignPreviews) to High(FDesignPreviews) do
    FDesignPreviews[I].Free;
  for I := Low(FCommandIndex) to High(FCommandIndex) do
    FCommandIndex[I].Free;
  FFavorites.Free;
  FTabPanels.Free;
  FPages.Free;
  inherited;
end;

procedure TFreePDFVCLRibbon.AddTab(const ACaption: string);
var
  Page, TabPanel: TPanel;
  TabText: TLabel;
  W, X: Integer;
begin
  Page := TPanel.Create(Self);
  Page.Parent := FContent;
  Page.Align := alClient;
  Page.BevelOuter := bvNone;
  Page.DoubleBuffered := True;
  Page.Visible := False;
  FPages.Add(Page);

  // Self.Canvas erst nach Zuweisung von Parent verwenden.
  // Der Canvas-Zugriff würde das Fensterhandle bereits beim Erzeugen anlegen.
  W := Max(64, Length(RibbonText(ACaption)) * 7 + 18);
  X := 4;
  if FTabPanels.Count > 0 then
    with TPanel(FTabPanels[FTabPanels.Count - 1]) do
      X := Left + Width + 2;
  TabPanel := TPanel.Create(Self);
  TabPanel.Parent := FTabs;
  TabPanel.BevelOuter := bvNone;
  TabPanel.SetBounds(X, 1, W, RB_TAB_HEIGHT - 1);
  TabPanel.Tag := FPages.Count - 1;
  TabPanel.Cursor := crHandPoint;
  TabPanel.OnClick := TabClick;
  TabPanel.OnDblClick := TabDoubleClick;
  TabText := TLabel.Create(Self);
  TabText.Parent := TabPanel;
  TabText.Align := alClient;
  TabText.Alignment := taCenter;
  TabText.Layout := tlCenter;
  TabText.Transparent := True;
  // Schrift der Befehle und Dropdowns im VCL-Ribbon angleichen.
  TabText.Font.Name := 'Segoe UI';
  TabText.Font.Size := 8;
  TabText.Caption := RibbonText(ACaption);
  TabText.Tag := TabPanel.Tag;
  TabText.Cursor := crHandPoint;
  TabText.OnClick := TabClick;
  TabText.OnDblClick := TabDoubleClick;
  FTabPanels.Add(TabPanel);
  if TabPanel.Tag = 6 then
  begin
    TabPanel.OnMouseUp := FileTabMouseUp;
    TabText.OnMouseUp := FileTabMouseUp;
    UpdateFileTabHint;
  end;
end;

procedure TRibbonGroupCaption.Paint;
var
  BackRGB, TextRGB: TColor;
  PPI, Pad, LineHeight: Integer;
  function Blend(Back, Ink: Integer): Byte;
  begin
    // Gut erkennbare, aber dezente Linie in allen hellen/dunklen Designs.
    Result := (65 * Back + 35 * Ink + 50) div 100;
  end;
begin
  inherited Paint;
  if not (Parent is TPanel) then Exit;
  PPI := Max(96, Parent.CurrentPPI);
  Pad := RB_GROUP_CAPTION_INSET; // Schließt direkt an die vertikale Linie an.
  LineHeight := Max(1, MulDiv(1, PPI, 144));
  if (Width <= 2 * Pad) or (Height <= LineHeight) then Exit;
  BackRGB := ColorToRGB(TPanel(Parent).Color);
  TextRGB := ColorToRGB(Font.Color);
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := RGB(
    Blend(GetRValue(BackRGB), GetRValue(TextRGB)),
    Blend(GetGValue(BackRGB), GetGValue(TextRGB)),
    Blend(GetBValue(BackRGB), GetBValue(TextRGB)));
  Canvas.FillRect(Rect(Pad, 0, Width - Pad, LineHeight));
end;

procedure TRibbonGroupDivider.SetInk(AColor: TColor);
begin
  if FInk = AColor then Exit;
  FInk := AColor;
  Invalidate;
end;

procedure TRibbonGroupDivider.Paint;
var
  BackRGB, TextRGB: TColor;
begin
  if not (Parent is TPanel) or (Height <= 0) then Exit;
  BackRGB := ColorToRGB(TPanel(Parent).Color);
  TextRGB := ColorToRGB(FInk);
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := RGB(
    (65 * GetRValue(BackRGB) + 35 * GetRValue(TextRGB) + 50) div 100,
    (65 * GetGValue(BackRGB) + 35 * GetGValue(TextRGB) + 50) div 100,
    (65 * GetBValue(BackRGB) + 35 * GetBValue(TextRGB) + 50) div 100);
  Canvas.FillRect(Rect(0, 0, Width, Height));
end;

procedure TFreePDFVCLRibbon.AddGroup(TabIndex: Integer; const ACaption: string);
var
  Page, Group: TPanel;
  TitleLabel: TLabel;
begin
  Page := TPanel(FPages[TabIndex]);
  Group := TPanel.Create(Self);
  Group.Parent := Page;
  Group.BevelOuter := bvNone;
  Group.SetBounds(4, RB_GROUP_TOP, 74, RB_GROUP_HEIGHT);
  // Eine einzige physische Pixelspalte, ohne Abstand zum Nachbarn.
  with TRibbonGroupDivider.Create(Self) do
  begin
    Parent := Group;
    Align := alRight;
    Width := RB_GROUP_BEVEL_WIDTH;
    SetInk(FThemeText);
  end;
  Group.Tag := 0; // command count
  Group.DoubleBuffered := True;
  TitleLabel := TRibbonGroupCaption.Create(Self);
  TitleLabel.Parent := Group;
  TitleLabel.Align := alBottom;
  TitleLabel.AutoSize := False;
  TitleLabel.Height := RB_GROUP_CAPTION_HEIGHT;
  TitleLabel.Font.Name := 'Segoe UI';
  TitleLabel.Font.Size := 7;
  TitleLabel.Alignment := taCenter;
  TitleLabel.Layout := tlCenter;
  TitleLabel.Caption := RibbonText(ACaption);
  TitleLabel.Transparent := True;
end;

function RibbonCompactGroup(TabIndex: Integer; const GroupName: string): Boolean;
begin
  Result := ((TabIndex = 1) and (GroupName = 'Anzeigen')) or
    (((TabIndex = 7) and (GroupName = 'Zeichenoptionen')) or
     ((TabIndex = 2) and (GroupName = 'Schrift'))) or
    ((TabIndex = 1) and ((GroupName = 'Bilder') or (GroupName = 'Seiten') or (GroupName = 'Anzeigen'))) or
    ((TabIndex = 6) and (GroupName <> 'Dokument') and
      (GroupName <> 'Programm') and (GroupName <> 'E-Mail')) or
    ((TabIndex = 5) and (GroupName = 'Updates')) or
    ((TabIndex = 10) and ((GroupName = 'Allgemein') or (GroupName = 'Sitzungswiederherstellung') or (GroupName = 'Standardansicht')));
end;

function RibbonGroupTitle(Group: TPanel): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to Group.ControlCount - 1 do
    if Group.Controls[I] is TLabel then
      if TLabel(Group.Controls[I]).Align = alBottom then
        Exit(RibbonGermanText(TLabel(Group.Controls[I]).Caption));
end;

function TFreePDFVCLRibbon.DisplayCaption(CommandId: Integer;
  const Caption: string): string;
begin
  Result := RibbonText(Caption);
  if SameText(PDFLanguage, 'en') then
  begin
    case CommandId of
      237: Result := 'Send by' + #13#10 + 'email...';
      107: Result := 'Open' + #13#10 + 'workspaces';
      108: Result := 'Manage' + #13#10 + 'workspaces';
      196: Result := 'Save' + #13#10 + 'workspace';
      110: Result := 'Search' + #13#10 + 'PDF';
      111: Result := 'Search all' + #13#10 + 'PDFs';
      261: Result := 'PDF Time' + #13#10 + 'Machine';
      119: Result := 'Split' + #13#10 + 'view';
      129: Result := 'Undo'; 130: Result := 'Redo';
      178: Result := 'Scale'; 179: Result := 'Measure color'; 180: Result := 'Measure report';
      120: Result := 'Compare PDFs' + #13#10 + 'visually';
      123: Result := 'Insert' + #13#10 + 'text';
      124: Result := 'Highlight' + #13#10 + 'text';
      126: Result := 'Add' + #13#10 + 'comment';
      127: Result := 'Manage' + #13#10 + 'comments';
      133: Result := 'Insert' + #13#10 + 'image';
      134: Result := 'Add' + #13#10 + 'signature';
      135: Result := 'Add' + #13#10 + 'hyperlink';
      177: Result := 'Manage' + #13#10 + 'hyperlinks';
      137: Result := 'Text' + #13#10 + 'watermark';
      138: Result := 'Image' + #13#10 + 'watermark';
      141: Result := 'Document properties';
      260: Result := 'Reduce PDF' + #13#10 + 'size...';
      142: Result := 'PDF' + #13#10 + 'attachments';
      143: Result := 'Extract' + #13#10 + 'images';
      184: Result := 'Preview' + #13#10 + 'redaction';
      146: Result := 'Mark for' + #13#10 + 'redaction';
      233: Result := 'Delete' + #13#10 + 'page';
      234: Result := 'Rotate page' + #13#10 + '90° right';
      235: Result := 'Rotate page' + #13#10 + '90° left';
      238: Result := 'Insert PDF' + #13#10 + 'before...';
      239: Result := 'Insert PDF' + #13#10 + 'after...';
      236: Result := 'Extract' + #13#10 + 'page';
      194: Result := 'Apply' + #13#10 + 'redaction';
      245: Result := 'Personal bookmarks ' + #$25BE;
      153: Result := 'Theme ' + #$25BE;
      154: Result := 'Modern Light';
      155: Result := 'Classic Gray';
      156: Result := 'Classic Blue';
      157: Result := 'Ice Gray';
      149: Result := 'Feature' + #13#10 + 'overview';
      150: Result := 'About' + #13#10 + 'FreePDF64';
      223: Result := 'Check for' + #13#10 + 'updates';
      224: Result := 'Merge' + #13#10 + 'PDFs';
      232: Result := 'Check required' + #13#10 + 'fields';
      229: Result := 'Edit PDF' + #13#10 + 'objects';
    end;
    Exit;
  end;
  case CommandId of
    237: Result := 'Per E-Mail' + #13#10 + 'senden...';
    107: Result := 'Arbeitsbereiche' + #13#10 + 'öffnen';
    108: Result := 'Arbeitsbereiche' + #13#10 + 'verwalten';
    196: Result := 'Arbeitsbereich' + #13#10 + 'speichern';
    110: Result := 'PDF' + #13#10 + 'durchsuchen';
    111: Result := 'Alle PDFs' + #13#10 + 'durchsuchen';
    261: Result := 'PDF-' + #13#10 + 'Zeitmaschine';
    119: Result := 'Ansicht' + #13#10 + 'teilen';
    129: Result := 'Rückgängig';
    130: Result := 'Wiederholen';
    178: Result := 'Maßstab';
    179: Result := 'Messfarbe';
    180: Result := 'Messbericht';
    120: Result := 'PDFs visuell' + #13#10 + 'vergleichen';
    123: Result := 'Text' + #13#10 + 'einfügen';
    124: Result := 'Text' + #13#10 + 'hervorheben';
    126: Result := 'Kommentar' + #13#10 + 'hinzufügen';
    127: Result := 'Kommentare' + #13#10 + 'verwalten';
    133: Result := 'Bild' + #13#10 + 'einfügen';
    134: Result := 'Unterschrift' + #13#10 + 'hinzufügen';
    135: Result := 'Hyperlink' + #13#10 + 'hinzufügen';
    177: Result := 'Hyperlinks' + #13#10 + 'verwalten';
    137: Result := 'Text-' + #13#10 + 'wasserzeichen';
    138: Result := 'Bild-' + #13#10 + 'wasserzeichen';
    141: Result := 'Dokumenteigenschaften';
    260: Result := 'PDF-Dateigröße' + #13#10 + 'reduzieren...';
    142: Result := 'PDF-' + #13#10 + 'Anlagen';
    143: Result := 'Bilder' + #13#10 + 'extrahieren';
    184: Result := 'Schwärzung' + #13#10 + '(Vorschau)';
    146: Result := 'Zum Schwärzen' + #13#10 + 'markieren';
    233: Result := 'Seite' + #13#10 + 'löschen';
    234: Result := 'Seite 90°' + #13#10 + 'nach rechts';
    235: Result := 'Seite 90°' + #13#10 + 'nach links';
    238: Result := 'PDF davor' + #13#10 + 'einfügen...';
    239: Result := 'PDF danach' + #13#10 + 'einfügen...';
    236: Result := 'Seite' + #13#10 + 'extrahieren';
    194: Result := 'Endgültig' + #13#10 + 'schwärzen';
    245: Result := 'Lesezeichen ' + #$25BE;
    153: Result := 'Design ' + #$25BE;
    154: Result := 'Modern Hell';
    155: Result := 'Klassisch Grau';
    156: Result := 'Klassisch Blau';
    157: Result := 'Eisgrau';
    149: Result := 'Funktions-' + #13#10 + 'übersicht';
    150: Result := 'Über' + #13#10 + 'FreePDF64';
    223: Result := 'Nach Updates' + #13#10 + 'suchen';
    224: Result := 'PDFs' + #13#10 + 'zusammenführen';
    232: Result := 'Pflichtfelder' + #13#10 + 'prüfen';
    229: Result := 'PDF-Objekte' + #13#10 + 'bearbeiten';
  end;
end;

function TFreePDFVCLRibbon.ResolveIconFile(CommandId: Integer;
  Large, Enabled: Boolean): string;
var
  SizeCode, ColorCode, Folder, Candidate: string;
  Depth: Integer;
begin
  // Das tatsächliche Symbolverzeichnis suchen, beim IDE-Start auch in den üblichen
  // Delphi-Ausgabeverzeichnissen (Win64\Debug, Win64\Release).
  // Vorhandene eingebettete Tabler-Symbole für die neuen PDF-Ansichtsbefehle verwenden.
  case CommandId of
    237: CommandId := 142; // embedded attachment glyph
    214: CommandId := 207; // original size
    215: CommandId := 119; // split view
    216: CommandId := 114; // page list
    245: CommandId := 114; // embedded navigation glyph
    217: CommandId := 145; // Vorläufiger Ersatz für das Handwerkzeug
    218: CommandId := 210; // previous page arrow, embedded Tabler icon
    219: CommandId := 211; // next page arrow, embedded Tabler icon
    259: CommandId := 104;
    261: CommandId := 114; // Platzhalter fuer das gezeichnete Uhrsymbol
    260: CommandId := 104; // vorhandenes eingebettetes Speichern-Symbol
    220: CommandId := 104; // save-as uses existing embedded save glyph
    230: CommandId := 210;
    231: CommandId := 211;
    232: CommandId := 141;
    234: CommandId := 204;
    235: CommandId := 203;
    238: CommandId := 210; // embedded left arrow
    239: CommandId := 211; // embedded right arrow
    236: CommandId := 143;
    233: CommandId := 163;
    229: CommandId := 168; // Embedded monochrome drawing icon
    224: CommandId := 120; // Eingebettetes PDF-Vergleichssymbol als Ersatz verwenden
    // Vorhandene einfarbige Tabler-Ressourcen für die kompakten Optionen verwenden.
    // Sie sind bereits in der EXE eingebettet; kein externes Symbolverzeichnis erforderlich.
    225: CommandId := 167; // Home / Windows startup
    226: CommandId := 201; // Minimize / smaller
    227: CommandId := 142; // Tray / attachments panel
    240..242: CommandId := 167;
    228: CommandId := 135; // Link / PDF file association
  end;
  SizeCode := '_S';
  if Large then SizeCode := '_L';
  ColorCode := '';
  if not Enabled then ColorCode := '_D'
  else if (GetRValue(ColorToRGB(FThemeBackground)) * 299 +
           GetGValue(ColorToRGB(FThemeBackground)) * 587 +
           GetBValue(ColorToRGB(FThemeBackground)) * 114) < 128000 then
    ColorCode := '_W';
  // Vorrangig eingebettete Symbole verwenden; kein externer Ordner erforderlich.
  Candidate := 'cmd' + IntToStr(CommandId) + SizeCode + ColorCode + '.bmp';
  if FindResource(HInstance, PChar(StringReplace(UpperCase(ChangeFileExt(Candidate, '')), '-', '_NEG_', [rfReplaceAll])), RT_RCDATA) <> 0 then
    Exit(Candidate);
  if Large then
  begin
    Candidate := 'cmd' + IntToStr(CommandId) + '_S' + ColorCode + '.bmp';
    if FindResource(HInstance, PChar(StringReplace(UpperCase(ChangeFileExt(Candidate, '')), '-', '_NEG_', [rfReplaceAll])), RT_RCDATA) <> 0 then
      Exit(Candidate);
  end;
  if ColorCode <> '' then
  begin
    Candidate := 'cmd' + IntToStr(CommandId) + SizeCode + '.bmp';
    if FindResource(HInstance, PChar(StringReplace(UpperCase(ChangeFileExt(Candidate, '')), '-', '_NEG_', [rfReplaceAll])), RT_RCDATA) <> 0 then
      Exit(Candidate);
  end;
  Folder := IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0)));
  Result := '';
  for Depth := 0 to 4 do
  begin
    Candidate := Folder + 'RibbonIconsTabler' + PathDelim + 'cmd' +
      IntToStr(CommandId) + SizeCode + ColorCode + '.bmp';
    if FileExists(Candidate) then Exit(Candidate);
    // Bei fehlender großer Bitmap muss das Symbol sichtbar bleiben.
    if Large then
    begin
      Candidate := Folder + 'RibbonIconsTabler' + PathDelim + 'cmd' +
        IntToStr(CommandId) + '_S' + ColorCode + '.bmp';
      if FileExists(Candidate) then Exit(Candidate);
    end;
    // Nur bei fehlender Farbvariante auf die normale einfarbige Datei zurückgreifen,
    // niemals auf das Symbol eines anderen Befehls.
    if ColorCode <> '' then
    begin
      Candidate := Folder + 'RibbonIconsTabler' + PathDelim + 'cmd' +
        IntToStr(CommandId) + SizeCode + '.bmp';
      if FileExists(Candidate) then Exit(Candidate);
    end;
    Folder := ExtractFileDir(ExcludeTrailingPathDelimiter(Folder));
    if Folder = '' then Break;
    Folder := IncludeTrailingPathDelimiter(Folder);
  end;
end;

procedure DrawFitPageIcon(ABitmap: Vcl.Graphics.TBitmap; ABackground: TColor); forward;

procedure TFreePDFVCLRibbon.LoadGlyph(Button: TSpeedButton; CommandId: Integer);
var
  Filename: string;
  IconId, GlyphWidth, GlyphHeight: Integer;
begin
  if (CommandId in [248,249,250]) or (CommandId = 10000) then
  begin
    if Button is TRibbonSpeedButton then
    begin
      TRibbonSpeedButton(Button).SetViewModeIcon(1, Button.Font.Color);
      if CommandId = 10000 then
      begin
        with TRibbonSpeedButton(Button).FIcon.Canvas do
        begin
          Brush.Style := bsSolid; Brush.Color := clFuchsia;
          FillRect(Rect(0,0,24,24)); Brush.Style := bsClear;
          Pen.Color := Button.Font.Color; Pen.Width := 2;
          Polygon([Point(10,2),Point(12,7),Point(18,7),Point(14,11),
            Point(16,17),Point(10,14),Point(4,17),Point(6,11),Point(2,7),Point(8,7)]);
          Ellipse(14,14,23,23); Ellipse(17,17,20,20);
          Brush.Style := bsSolid;
        end;
      end;
      Button.Glyph.SetSize(24,24);
      Button.Glyph.Canvas.Brush.Color := clFuchsia;
      Button.Glyph.Canvas.FillRect(Rect(0,0,24,24));
      Button.Glyph.TransparentColor := clFuchsia;
      Button.Glyph.Transparent := True;
      Button.Invalidate;
    end;
    Exit;
  end;
  if CommandId in [252..254] then
  begin
    Button.Glyph.SetSize(0, 0);
    if Button is TRibbonSpeedButton then TRibbonSpeedButton(Button).FIcon.SetSize(0, 0);
    case CommandId of
      252: Button.Font.Style := [fsBold];
      253: Button.Font.Style := [fsItalic];
      254: Button.Font.Style := [fsUnderline];
    end;
    Exit;
  end;
  IconId := CommandId;
  // Das Symbol zeigt den nächsten verfügbaren Ansichtsmodus, nicht den aktuellen.
  // Die eigentlichen Symbole 215/216 zeichnet SetViewModeIcon weiter unten.
  // Das Ressourcensymbol dient nur als transparenter Platzhalter für das Textlayout.
  Filename := ResolveIconFile(IconId, Button.Layout = blGlyphTop,
    Button.Enabled);
  if Button is TRibbonSpeedButton then
  begin
    // Auch bei 250 % DPI den eigenen Symbolrenderer verwenden.
    // Das native Symbol ist ein transparenter Platzhalter für das VCL-Textlayout.
    // Bei 4K Platz für das größere selbst gezeichnete Kompaktsymbol reservieren.
    TRibbonSpeedButton(Button).SetRibbonIcon(Filename);
    GlyphWidth := TRibbonSpeedButton(Button).FIcon.Width;
    GlyphHeight := TRibbonSpeedButton(Button).FIcon.Height;
    // Symbol und aktuellen Ansichtsstatus auch nach Registerkartenwechsel synchron halten.
    // 215 wechselt zwischen Einzel- und Doppelseite, 216 zwischen seitenweisem und fortlaufendem Scrollen.
    if CommandId = 215 then
    begin
      if Button.Caption = RibbonText('Einzelansicht') then
        TRibbonSpeedButton(Button).SetViewModeIcon(1, Button.Font.Color)
      else
        TRibbonSpeedButton(Button).SetViewModeIcon(2, Button.Font.Color);
    end
    else if CommandId = 216 then
    begin
      if Button.Caption = RibbonText('Durchgehend') then
        TRibbonSpeedButton(Button).SetViewModeIcon(4, Button.Font.Color)
      else
        TRibbonSpeedButton(Button).SetViewModeIcon(3, Button.Font.Color);
    end;
    if (CommandId = 261) or (CommandId in [135,137,146,177,181,182,183,184,217,226,227,233]) then
    begin
      IconId := CommandId;
      if (CommandId = 217) and ((Button.Caption = 'Hand: Ein') or (Button.Caption = 'Hand: On')) then IconId := 1217;
      TRibbonSpeedButton(Button).SetViewModeIcon(IconId, Button.Font.Color);
    end;
    if Filename <> '' then
    begin
      if (GlyphWidth > 0) and (GlyphHeight > 0) then
        Button.Glyph.SetSize(GlyphWidth, GlyphHeight)
      else if not LoadEmbeddedRibbonBitmap(Button.Glyph, Filename) then
        Button.Glyph.LoadFromFile(Filename);
      if FFourKGeometryApplied and (Button.Layout = blGlyphLeft) then
        Button.Glyph.SetSize(44, 36);
      Button.Glyph.Canvas.Brush.Color := clFuchsia;
      Button.Glyph.Canvas.FillRect(Rect(0, 0, Button.Glyph.Width,
        Button.Glyph.Height));
      Button.Glyph.TransparentColor := clFuchsia;
      Button.Glyph.Transparent := True;
      Button.NumGlyphs := 1;
    end
    else
      Button.Glyph := nil;
  end;
end;

// Scharfes 16×16-Symbol für „Seite anpassen“ direkt in Originalgröße zeichnen,
// statt eine detaillierte Bitmap zu verkleinern. Nur bei neuer Ribbon-Palette aktualisieren.
procedure DrawFitPageIcon(ABitmap: Vcl.Graphics.TBitmap; ABackground: TColor);
var
  Ink: TColor;
  Brightness: Integer;
begin
  Brightness := GetRValue(ColorToRGB(ABackground)) * 299 +
    GetGValue(ColorToRGB(ABackground)) * 587 +
    GetBValue(ColorToRGB(ABackground)) * 114;
  if Brightness < 128000 then Ink := clWhite else Ink := clBlack;
  ABitmap.PixelFormat := pf24bit;
  ABitmap.SetSize(16, 16);
  ABitmap.Canvas.Brush.Color := clFuchsia;
  ABitmap.Canvas.FillRect(Rect(0, 0, 16, 16));
  ABitmap.Canvas.Pen.Color := Ink;
  ABitmap.Canvas.Pen.Width := 1;
  // Vier einfache Eckmarkierungen um eine Seite, ohne kleine Pfeilspitzen.
  with ABitmap.Canvas do
  begin
    MoveTo(2, 6); LineTo(2, 2); LineTo(6, 2);
    MoveTo(10, 2); LineTo(14, 2); LineTo(14, 6);
    MoveTo(2, 10); LineTo(2, 14); LineTo(6, 14);
    MoveTo(10, 14); LineTo(14, 14); LineTo(14, 10);
    // Ein zentrierter Seitenumriss macht den Befehl bei 100 % DPI erkennbar.
    Rectangle(6, 5, 11, 12);
  end;
  ABitmap.TransparentMode := tmFixed;
  ABitmap.TransparentColor := clFuchsia;
  ABitmap.Transparent := True;
end;

procedure TFreePDFVCLRibbon.RefreshCommandIcons;
var
  I, J, K: Integer;
  Page, Group: TPanel;
  C: TControl;
  IconFile: string;
begin
  // Nur bei Änderungen der Farbpalette oder des Befehlszustands aktualisieren.
  for I := 0 to FPages.Count - 1 do
  begin
    Page := TPanel(FPages[I]);
    for J := 0 to Page.ControlCount - 1 do
      if Page.Controls[J] is TPanel then
      begin
        Group := TPanel(Page.Controls[J]);
        for K := 0 to Group.ControlCount - 1 do
        begin
          C := Group.Controls[K];
          if C is TSpeedButton then
          begin
            LoadGlyph(TSpeedButton(C), C.Tag);
          end
          else if C is TImage then
          begin
            IconFile := ResolveIconFile(C.Tag, False, C.Enabled);
            if C.Tag = 115 then
              DrawFitPageIcon(TImage(C).Picture.Bitmap, FThemeBackground)
            else if IconFile <> '' then
            begin
              if not LoadEmbeddedRibbonBitmap(TImage(C).Picture.Bitmap, IconFile) then
                TImage(C).Picture.Bitmap.LoadFromFile(IconFile);
              TImage(C).Picture.Bitmap.TransparentMode := tmFixed;
              TImage(C).Picture.Bitmap.TransparentColor := clFuchsia;
              TImage(C).Picture.Bitmap.Transparent := True;
            end;
          end;
        end;
      end;
  end;
end;

procedure TFreePDFVCLRibbon.AddCommand(TabIndex, CommandId: Integer;
  const ACaption: string; IsCombo: Boolean);
var
  Page, Group: TPanel;
  I, Col, RowIndex, ButtonWidth, CellWidth, LeftPos, TopPos: Integer;
  Button: TSpeedButton;
  Combo: TComboBox;
  LabelControl: TLabel;
  IconControl: TImage;
  IconFile: string;
  Compact: Boolean;
  GroupName: string;
begin
  Page := TPanel(FPages[TabIndex]);
  Group := nil;
  for I := Page.ControlCount - 1 downto 0 do
    if Page.Controls[I] is TPanel then
    begin
      Group := TPanel(Page.Controls[I]);
      Break;
    end;
  if Group = nil then Exit;
  GroupName := RibbonGroupTitle(Group);
  Compact := RibbonCompactGroup(TabIndex, GroupName);
  if Compact then
  begin
    if (TabIndex = 1) and (GroupName = 'Seiten') then
    begin
      Col := 0;
      RowIndex := Group.Tag;
      CellWidth := 175;
      LeftPos := 6;
    end
    else if (TabIndex = 1) and (GroupName = 'Anzeigen') then
    begin
      // Kompaktes dreispaltiges Layout mit den bisherigen drei Zeilen,
      // jedoch ohne übergroße Abstände von mehr als 60 Pixeln zwischen Befehlen.
      case CommandId of
        116: begin Col := 1; RowIndex := 0; end;
        117: begin Col := 1; RowIndex := 1; end;
        214: begin Col := 2; RowIndex := 0; end;
        215: begin Col := 2; RowIndex := 1; end;
        216: begin Col := 2; RowIndex := 2; end;
      else
        begin Col := 0; RowIndex := Group.Tag; end;
      end;
      case Col of
        0: begin LeftPos := 6; CellWidth := 132; end;
        1: begin LeftPos := 140; CellWidth := 82; end;
        2: begin LeftPos := 224; CellWidth := 154; end;
      else
        begin LeftPos := 380; CellWidth := 180; end;
      end;
    end
    else
    begin
      if ((TabIndex = 10) and (GroupName = 'Allgemein')) or (TabIndex = 6) then
      begin
        Col := Group.Tag div 2;
        RowIndex := Group.Tag mod 2;
      end
      else
      begin
        Col := Group.Tag div 3;
        RowIndex := Group.Tag mod 3;
      end;
      if (TabIndex = 6) or (TabIndex = 10) then
      begin
        if GroupName = 'Datei' then CellWidth := 225
        else if GroupName = 'Senden' then CellWidth := 190
        else if GroupName = 'Export' then CellWidth := 190
        else if GroupName = 'Standardansicht' then CellWidth := 230
        else if GroupName = 'Sitzungswiederherstellung' then CellWidth := 260
        else if GroupName = 'Allgemein' then CellWidth := 260
        else if GroupName = 'Dokument' then CellWidth := 205
        else if GroupName = 'Programm' then CellWidth := 135
        else CellWidth := 165;
      end
      else if (TabIndex = 5) and (GroupName = 'Updates') then CellWidth := 160
      else if (TabIndex = 1) and (GroupName = 'Bilder') then CellWidth := 146
      else if (TabIndex = 1) and (GroupName = 'Anzeigen') then CellWidth := 205
      else if (TabIndex = 2) and (GroupName = 'Schrift') then CellWidth := 245
      else CellWidth := 238;
      if (TabIndex = 10) and (GroupName = 'Allgemein') then
      begin
        if Col = 0 then
        begin
          LeftPos := 6;
          CellWidth := 150;
        end
        else
        begin
          LeftPos := 158 + (Col - 1) * 220;
          CellWidth := 220;
        end;
      end
      else
        LeftPos := 6 + Col * CellWidth;
    end;
    TopPos := RB_ROW_TOP + RowIndex * RB_ROW_STEP;
    ButtonWidth := CellWidth - 8;
  end
  else
  begin
    ButtonWidth := 69;
    case CommandId of
      237: ButtonWidth := 100;
      107,108,196: ButtonWidth := 105;
      110,111: ButtonWidth := 85;
      261: ButtonWidth := 100;
      119,120: ButtonWidth := 95;
      129,130: ButtonWidth := 86;
      178,179,180: ButtonWidth := 96;
      123: ButtonWidth := 72;
      124: ButtonWidth := 100;
      229: ButtonWidth := 112; // Wider object editing button
      126,127: ButtonWidth := 83;
      133,134,135,177: ButtonWidth := 83;
      137,138: ButtonWidth := 102;
      141: ButtonWidth := 155;
      260: ButtonWidth := 120;
      217: ButtonWidth := 105;
      184: ButtonWidth := 120;
      146: ButtonWidth := 132;
      233..236, 238, 239: ButtonWidth := 105;
      142,143: ButtonWidth := 77;
      153: ButtonWidth := 85;
      154,155,156: ButtonWidth := 105;
      157: ButtonWidth := 105;
      159,160: ButtonWidth := 72;
      149: ButtonWidth := 111;
      230, 231, 232: ButtonWidth := 112;
      224: ButtonWidth := 110;
      150: ButtonWidth := 84;
      223: ButtonWidth := 105;
      194: ButtonWidth := 94;
    end;
    // Zwei Pixel Abstand verhindern überlappende Hervorhebungsflächen.
    LeftPos := Group.Width - 3;
    if Group.Tag = 0 then LeftPos := 5;
    TopPos := RB_ROW_TOP;
  end;
  if (TabIndex = 1) and (GroupName = 'Seiten') and (CommandId = 212) then
  begin
    FPageEdit := TEdit.Create(Self);
    FPageEdit.Parent := Group;
    FPageEdit.Tag := 212;
    FPageEdit.Font.Name := 'Segoe UI';
    FPageEdit.Font.Size := 9;
    FPageEdit.SetBounds(LeftPos + 4, TopPos, 154, RB_ROW_HEIGHT);
    FPageEdit.Text := 'Seite – von –';
    FPageEdit.Enabled := False;
    FPageEdit.Hint := RibbonText('Seitennummer eingeben und Enter drücken');
    FPageEdit.Hint := DetailedRibbonHint(212);
    FPageEdit.ShowHint := True;
    FPageEdit.OnKeyDown := PageEditKeyDown;
  end
  else if IsCombo then
  begin
    // Die kompakte Auswahlliste verwendet wie die Befehlsflächen eine 8-pt-Schrift.
    // Das Tabler-Symbol belegt links 18 Pixel, ohne die Zeile zu verschieben.
    IconFile := ResolveIconFile(CommandId, False, True);
    if not (CommandId in [243,244,255]) and ((IconFile <> '') or (CommandId = 115)) then
    begin
      IconControl := TImage.Create(Self);
      IconControl.Parent := Group;
      IconControl.Tag := CommandId;
      IconControl.SetBounds(LeftPos + 2, TopPos + 5, 16, 16);
      if CommandId = 115 then
        DrawFitPageIcon(IconControl.Picture.Bitmap, FThemeBackground)
      else if not LoadEmbeddedRibbonBitmap(IconControl.Picture.Bitmap, IconFile) then
        IconControl.Picture.Bitmap.LoadFromFile(IconFile);
      IconControl.Picture.Bitmap.TransparentColor := clFuchsia;
      IconControl.Picture.Bitmap.TransparentMode := tmFixed;
      IconControl.Picture.Bitmap.Transparent := True;
      IconControl.Transparent := True;
      IconControl.Stretch := False;
      IconControl.ShowHint := True;
      IconControl.Hint := DetailedRibbonHint(CommandId);
      if CommandId = 115 then
      begin
        IconControl.Cursor := crHandPoint;
        IconControl.OnClick := FitPageClick;
      end;
    end;
    LabelControl := TLabel.Create(Self);
    LabelControl.Parent := Group;
    LabelControl.Tag := CommandId;
    if CommandId = 115 then LabelControl.Caption := RibbonText('Seite anpassen')
    else LabelControl.Caption := RibbonText(ACaption);
    LabelControl.Font.Name := 'Segoe UI';
    LabelControl.Font.Size := 8;
    LabelControl.Alignment := taLeftJustify;
    LabelControl.Layout := tlCenter;
    LabelControl.AutoSize := False;
    if CommandId = 115 then
      LabelControl.SetBounds(LeftPos + 21, TopPos, 104, 26)
    else
      LabelControl.SetBounds(LeftPos + 21, TopPos, 71, 26);
    if CommandId = 115 then
    begin
      LabelControl.Cursor := crHandPoint;
      LabelControl.Font.Style := [];
      LabelControl.Hint := DetailedRibbonHint(115);
      LabelControl.ShowHint := True;
      LabelControl.OnClick := FitPageClick;
    end;
    if CommandId in [243,244,255] then
      LabelControl.SetBounds(6, TopPos, 135, 26);
    LabelControl.Transparent := True;
    if CommandId = 115 then
    begin
      // Native VCL-Schaltfläche mit Maus- und Druckrückmeldung, ohne Unterstreichung.
      if IconControl <> nil then IconControl.Visible := False;
      LabelControl.Visible := False;
      Button := TRibbonSpeedButton.Create(Self);
      Button.Parent := Group;
      Button.Tag := 115;
      Button.Caption := RibbonText('Seite anpassen');
      Button.Flat := True;
      Button.Layout := blGlyphLeft;
      Button.Margin := 3;
      Button.Spacing := 3;
      Button.Font.Name := 'Segoe UI';
      Button.Font.Size := 8;
      Button.SetBounds(LeftPos + 1, TopPos, 127, 26);
      LoadGlyph(Button, 115);
      Button.Hint := DetailedRibbonHint(115);
      Button.ShowHint := True;
      Button.OnClick := FitPageClick;
      Button.OnMouseUp := FavoriteMouseUp;
    end;
    Combo := TComboBox.Create(Self);
    Combo.Parent := Group;
    Combo.Tag := CommandId;
    Combo.Style := csDropDownList;
    Combo.Font.Name := 'Segoe UI';
    Combo.Font.Size := 8;
    if CommandId = 115 then Combo.Hint := RibbonText('Zoommodus auswählen')
    else Combo.Hint := RibbonText(ACaption);
    if DetailedRibbonHint(CommandId) <> '' then
      Combo.Hint := DetailedRibbonHint(CommandId);
    Combo.ShowHint := True;
    if CommandId = 115 then
      // Der Zoommodus ist unabhängig von der Aktion Seite anpassen.
      // In der dritten Zeile direkt unter Seite anpassen platzieren.
      Combo.SetBounds(6, RB_ROW_TOP + 2 * RB_ROW_STEP, 124, 25)
    else
      if (TabIndex = 2) and (GroupName = 'Schrift') and
         (CommandId in [174, 175]) then
        // Nur die beiden Schriftauswahllisten 4 Pixel nach rechts verschieben; rechten Rand beibehalten.
        Combo.SetBounds(LeftPos + 96, TopPos, Max(60, ButtonWidth - 100), 26)
      else
        Combo.SetBounds(LeftPos + 92, TopPos, Max(60, ButtonWidth - 96), 26);
    if CommandId = 244 then Combo.SetBounds(145, RB_ROW_TOP, 175, 25);
    if CommandId = 255 then Combo.SetBounds(145, RB_ROW_TOP + RB_ROW_STEP, 175, 25);
    if CommandId = 243 then Combo.SetBounds(145, RB_ROW_TOP + 2 * RB_ROW_STEP, 175, 25);
    if CommandId in [115, 243, 244, 255] then Combo.DropDownCount := 12;
    Combo.OnChange := ComboChanged;
    if CommandId = 115 then
      TRibbonComboBoxAccess(Combo).OnMouseUp := FavoriteMouseUp;
  end
  else
  begin
    Button := TRibbonSpeedButton.Create(Self);
    Button.Parent := Group;
    Button.Tag := CommandId;
    if (CommandId = 104) and (TabIndex = 0) then
      Button.Hint := RibbonText('Änderungen direkt in der geöffneten PDF speichern (Strg+S).')
    else if CommandId = 223 then
      if SameText(PDFLanguage, 'en') then Button.Hint := 'Check for updates now'
      else Button.Hint := 'Jetzt nach Updates suchen'
    else if CommandId = 228 then
      Button.Hint := RibbonText('PDF-Dateien mit dem FreePDF64-Viewer verknüpfen...')
    else if CommandId = 108 then
    begin
      if SameText(PDFLanguage, 'en') then
        Button.Hint := 'Open the workspace manager to search, load, rename or delete saved workspaces.'
      else
        Button.Hint := 'Arbeitsbereiche öffnen, suchen, laden, umbenennen oder löschen.';
    end
    else if CommandId = 229 then
    begin
      if SameText(PDFLanguage, 'en') then
        Button.Hint := 'Edit existing PDF objects in the current document.'
      else
        Button.Hint := 'Vorhandene PDF-Objekte im aktuellen Dokument bearbeiten.';
    end
    else if CommandId = 149 then
      Button.Hint := RibbonText('Funktionsübersicht (F1)')
    else
      Button.Hint := RibbonText(ACaption);
    if DetailedRibbonHint(CommandId) <> '' then
      Button.Hint := DetailedRibbonHint(CommandId);
    Button.ShowHint := True;
    Button.Flat := True;
    // Registerkartenüberschriften behalten ihre geerbte Schrift.
    Button.Font.Name := 'Segoe UI';
    Button.Font.Size := 8;
    // Der Aktualisierungsbefehl ist auch ohne geöffnetes PDF verfügbar.
    // Textfarbe des aktiven Designs statt eines geerbten Grautons verwenden.
    if CommandId = 223 then
    begin
      Button.Enabled := True;
      if (GetRValue(ColorToRGB(FThemeBackground)) * 299 +
          GetGValue(ColorToRGB(FThemeBackground)) * 587 +
          GetBValue(ColorToRGB(FThemeBackground)) * 114) >= 128000 then
        Button.Font.Color := clBlack
      else
        Button.Font.Color := clWhite;
      Button.ParentFont := False;
    end;
    // Die gesamte Zeile bildet eine Schaltfläche:
    // Symbol, Beschriftung, Hervorhebung und Klickbereich bleiben zusammen.
    if Compact then
    begin
      Button.Caption := RibbonText(ACaption);
      Button.Layout := blGlyphLeft;
      Button.Margin := 3;
      Button.Spacing := 4;
      Button.SetBounds(LeftPos, TopPos, ButtonWidth, RB_ROW_HEIGHT);
    end
    else
    begin
      Button.Caption := DisplayCaption(CommandId, ACaption);
      Button.Layout := blGlyphTop;
      Button.Margin := 7;
      Button.Spacing := 5;
      Button.SetBounds(LeftPos, TopPos, ButtonWidth, RB_LARGE_HEIGHT);
    end;
    if CommandId = 245 then Button.OnClick := ShowBookmarkMenu
    else if CommandId = 153 then Button.OnClick := ShowDesignMenu
    else Button.OnClick := CommandClick;
    Button.OnMouseUp := FavoriteMouseUp;
    LoadGlyph(Button, CommandId);
  end;
  if (TabIndex = 1) and (GroupName = 'Anzeigen') and (CommandId = 216) then
  begin
    // Editierbare Zoom-Prozentanzeige in der dritten Zeile direkt unter Zoom -.
    FZoomEdit := TEdit.Create(Self);
    FZoomEdit.Parent := Group;
    FZoomEdit.Tag := 221;
    FZoomEdit.Font.Name := 'Segoe UI';
    FZoomEdit.Font.Size := 8;
    FZoomEdit.SetBounds(140, RB_ROW_TOP + 2 * RB_ROW_STEP, 74, 25);
    FZoomEdit.Text := '100%';
    FZoomEdit.Enabled := False;
    FZoomEdit.ShowHint := True;
    if SameText(PDFLanguage, 'en') then
      FZoomEdit.Hint := 'Enter zoom percentage and press Enter'
    else
      FZoomEdit.Hint := 'Zoom in % eingeben und Enter drücken';
    FZoomEdit.OnKeyDown := ZoomEditKeyDown;
  end;
  Group.Tag := Group.Tag + 1;
  if Compact then
  begin
    if (TabIndex = 1) and (GroupName = 'Anzeigen') then
      Group.Width := 378
    else if (TabIndex = 10) and (GroupName = 'Allgemein') then
      Group.Width := LeftPos + ButtonWidth + 6
    else
      Group.Width := Max(80, (Col + 1) * CellWidth + 6);
  end
  else
    Group.Width := LeftPos + ButtonWidth + 5;
end;

procedure TFreePDFVCLRibbon.FitRibbonWidths;
var
  B: Vcl.Graphics.TBitmap;
  I, J, K, N, Col, W, X, PPI, FirstCol, LastCol, Offset, TitleWidth: Integer;
  Page, Group: TPanel;
  C: TControl;
  Name: string;
  Compact: Boolean;
  Widths, Starts: array of Integer;
  Columns, Offsets, Needs: array of Integer;
  function D(V: Integer): Integer;
  begin
    Result := MulDiv(V, PPI, 96);
  end;
  function Measure(const S: string; AFont: TFont): Integer;
  var
    R: TRect;
  begin
    B.Canvas.Font.Assign(AFont);
    R := Rect(0, 0, 0, 0);
    DrawText(B.Canvas.Handle, PChar(S), Length(S), R,
      DT_CALCRECT or DT_NOPREFIX);
    Result := R.Right - R.Left;
  end;
  function CompactColumn(AControl: TControl): Integer;
  begin
    Result := 0;
    if (I = 2) and (Name = 'Schrift') then
    begin
      if AControl.Tag in [252..254] then Result := 1;
    end
    else if (I = 1) and (Name = 'Anzeigen') then
      case AControl.Tag of
        116,117,221: Result := 1;
        214,215,216: Result := 2;
        197: Result := 3;
      end
    else if (I = 1) and (Name = 'Bilder') then
      case AControl.Tag of
        204,203,206: Result := 1;
        208,209,207: Result := 2;
        218,219: Result := 3;
      end
    else if (I = 6) and (Name = 'Datei') then
    begin
      if AControl.Tag in [163, 220] then Result := 1;
    end
    else if (I = 6) and (Name = 'Export') then
    begin
      if AControl.Tag in [143, 237] then Result := 1;
    end
    else if (I = 10) and (Name = 'Allgemein') then
    begin
      if AControl.Tag in [227,228] then Result := 1
      else if AControl.Tag = 240 then Result := 2;
    end;
  end;
  function RequiredWidth(AControl: TControl; AGroupEnd: Boolean): Integer;
  var
    S: string;
    Btn: TSpeedButton;
    Combo: TComboBox;
    Q, IconWidth, TextPad: Integer;
  begin
    Result := 0;
    if AControl is TSpeedButton then
    begin
      Btn := TSpeedButton(AControl);
      S := Btn.Caption;
      // Am Gruppenende nur die sichtbare Beschriftung messen. Eine
      // unsichtbare Häkchen-Reserve erzeugte gerade unter 4K breite Lücken.
      if not AGroupEnd and (Btn.Tag in [225,226,227,240,241,242]) and
         (Pos('✓', S) = 0) then S := '✓ ' + S;
      Result := Measure(S, Btn.Font);
      if Btn.Layout = blGlyphLeft then
      begin
        IconWidth := Max(Btn.Glyph.Width, 24);
        if PPI >= 192 then IconWidth := Max(IconWidth, 44);
        // Kompakte Textzeilen behalten etwas weniger Rand am Gruppenende.
        TextPad := D(RB_BUTTON_TEXT_PAD);
        if AGroupEnd then
          TextPad := Min(TextPad, Max(D(RB_COMPACT_EDGE_PAD),
            2 * Max(0, Btn.Margin) + Max(0, Btn.Spacing) + D(2)));
        Result := Result + IconWidth + TextPad;
      end
      else
        // Wieder die urspruengliche Breite der grossen Befehlsbuttons,
        // einschliesslich Favoriten. Der aeussere Gruppenabstand bleibt null.
        Result := Max(Result + D(RB_BUTTON_TEXT_PAD), D(RB_BUTTON_MIN_WIDTH));
    end
    else if AControl is TCheckBox then
      Result := Measure(TCheckBox(AControl).Caption, TCheckBox(AControl).Font) + D(25)
    else if AControl is TLabel then
      Result := Measure(TLabel(AControl).Caption, TLabel(AControl).Font) + D(4)
    else if AControl is TImage then
      Result := AControl.Width
    else if AControl is TEdit then
    begin
      if AControl.Tag = 212 then S := '999999 von 999999' else S := '9999%';
      Result := Measure(S, TEdit(AControl).Font) + D(12);
    end
    else if AControl is TComboBox then
    begin
      Combo := TComboBox(AControl);
      Result := D(65);
      if Combo.Tag = 174 then
        Result := D(145) // Schriftartnamen können beliebig lang sein; Feldbreite begrenzen.
      else
        for Q := 0 to Combo.Items.Count - 1 do
          Result := Max(Result, Measure(Combo.Items[Q], Combo.Font) + D(24));
      if Combo.Tag = 115 then
        Result := Max(Result, Measure('Seitenbreite', Combo.Font) + D(24));
    end;
  end;
begin
  if not FLayoutReady or FMeasuringWidths or (Parent = nil) then Exit;
  if FUpdateDepth > 0 then
  begin
    FWidthsPending := True;
    Exit;
  end;
  if not HandleAllocated then
  begin
    FMeasuredPPI := 0;
    Exit;
  end;
  FMeasuringWidths := True;
  B := Vcl.Graphics.TBitmap.Create;
  DisableAlign;
  try
    PPI := Parent.CurrentPPI;
    FMeasuredPPI := PPI;
    for I := 0 to FPages.Count - 1 do
    begin
      Page := TPanel(FPages[I]);
      for J := 0 to Page.ControlCount - 1 do
      begin
        if not (Page.Controls[J] is TPanel) then Continue;
        Group := TPanel(Page.Controls[J]);
        Name := RibbonGroupTitle(Group);
        Compact := RibbonCompactGroup(I, Name);
        N := Group.ControlCount;
        SetLength(Widths, N); SetLength(Starts, N);
        SetLength(Columns, N); SetLength(Offsets, N); SetLength(Needs, N);
        for K := 0 to N - 1 do begin Widths[K] := 0; Columns[K] := -1; end;
        FirstCol := N;
        LastCol := -1;
        TitleWidth := 0;
        // Erster Durchlauf: Beschriftungen messen und Spaltenzuordnung festlegen.
        for K := 0 to N - 1 do
        begin
          C := Group.Controls[K];
          if (C is TLabel) and (TLabel(C).Align = alBottom) then
          begin
            TitleWidth := RequiredWidth(C, False); Continue;
          end;
          if C is TBevel then
          begin
            // Auch nach einem Monitor-DPI-Wechsel genau einen Pixel behalten.
            if (C is TRibbonGroupDivider) and (C.Width <> RB_GROUP_BEVEL_WIDTH) then
              C.Width := RB_GROUP_BEVEL_WIDTH;
            Continue;
          end;
          if not C.Visible then Continue;
          if Compact then Col := CompactColumn(C) else Col := LastCol + 1;
          Columns[K] := Col;
          FirstCol := Min(FirstCol, Col);
          LastCol := Max(LastCol, Col);
          Needs[K] := RequiredWidth(C, False);
          Offsets[K] := 0;
          if C is TLabel then
            if not (C.Tag in [243,244,255]) then Offsets[K] := D(22);
          if C is TComboBox then
            if C.Tag <> 115 then
            begin
              Offset := D(30);
              for X := 0 to N - 1 do
                if (Group.Controls[X] is TLabel) and ((Group.Controls[X].Tag = C.Tag) or
                  ((C.Tag in [243,244,255]) and (Group.Controls[X].Tag in [243,244,255]))) then
                  Offset := Max(Offset, D(22) + RequiredWidth(Group.Controls[X], False));
              Offsets[K] := Offset;
            end;
          Widths[Col] := Max(Widths[Col], Offsets[K] + Needs[K]);
        end;
        // Kompakte Symbol/Text-Befehle unmittelbar an der Gruppenaußenkante.
        // Die Mitte der Gruppe behält ihre bisherige Anordnung.
        for K := 0 to N - 1 do
          if Columns[K] >= 0 then
          begin
            C := Group.Controls[K];
            if (C is TSpeedButton) and (TSpeedButton(C).Layout = blGlyphLeft) then
            begin
              if (Columns[K] = FirstCol) or (Columns[K] = LastCol) then
                TSpeedButton(C).Margin := 2
              else
                TSpeedButton(C).Margin := 3;
            end;
          end;
        // Nur den äußeren Rand der letzten Spalte kompakter messen.
        if LastCol >= 0 then
        begin
          Widths[LastCol] := 0;
          for K := 0 to N - 1 do
            if Columns[K] = LastCol then
            begin
              Needs[K] := RequiredWidth(Group.Controls[K], True);
              Widths[LastCol] := Max(Widths[LastCol], Offsets[K] + Needs[K]);
            end;
        end;
        X := D(RB_GROUP_SIDE_PAD);
        for Col := 0 to LastCol do
        begin
          Starts[Col] := X;
          if Widths[Col] > 0 then Inc(X, Widths[Col] + D(RB_GROUP_COLUMN_GAP));
        end;
        Group.DisableAlign;
        try
          for K := 0 to N - 1 do
          begin
            Col := Columns[K];
            if Col < 0 then Continue;
            C := Group.Controls[K];
            W := Needs[K];
            if (C is TSpeedButton) or (C is TEdit) or (C is TComboBox) or
               (C is TCheckBox) then W := Widths[Col] - Offsets[K];
            C.SetBounds(Starts[Col] + Offsets[K], C.Top, Max(1, W), C.Height);
          end;
          // Die letzte Spalte braucht keinen weiteren Spaltenabstand.
          // Beschriftung und rechte Trennlinie passen weiterhin vollständig.
          if X > D(RB_GROUP_SIDE_PAD) then Dec(X, D(RB_GROUP_COLUMN_GAP));
          Group.Width := Max(X + D(RB_GROUP_SIDE_PAD) + RB_GROUP_BEVEL_WIDTH,
            TitleWidth + RB_GROUP_BEVEL_WIDTH);
        finally
          Group.EnableAlign;
        end;
      end;
    end;
    LayoutGroups;
  finally
    B.Free;
    EnableAlign;
    FMeasuringWidths := False;
  end;
end;

procedure TFreePDFVCLRibbon.LayoutGroups;
var
  TabIndex, I, X: Integer;
  Page: TPanel;
begin
  for TabIndex := 0 to FPages.Count - 1 do
  begin
    Page := TPanel(FPages[TabIndex]);
    X := 4;
    for I := 0 to Page.ControlCount - 1 do
      if (Page.Controls[I] is TPanel) and Page.Controls[I].Visible then
      begin
        Page.Controls[I].Left := X;
        Inc(X, Page.Controls[I].Width + RB_GROUP_GAP);
      end;
  end;
end;

procedure TFreePDFVCLRibbon.UpdateGroupViewport;
var
  Page: TPanel;
  I, X, Available, ArrowWidth, FullWidth: Integer;
  Group: TPanel;
  Overflow, OutOfSpace: Boolean;
begin
  if (Parent = nil) or not FLayoutReady or (FContent = nil) or
    (FActiveTab < 0) or (FActiveTab >= FPages.Count) then Exit;
  if FUpdateDepth > 0 then
  begin
    FViewportPending := True;
    Exit;
  end;
  Page := TPanel(FPages[FActiveTab]);
  ArrowWidth := 34;
  if FFourKGeometryApplied then ArrowWidth := 52;
  FullWidth := 4;
  for I := 0 to Page.ControlCount - 1 do
    if Page.Controls[I] is TPanel then
    begin
      Group := TPanel(Page.Controls[I]);
      if (FActiveTab = 1) and (((RibbonGroupTitle(Group) = 'Bilder') and not FShowImageTools) or
         ((RibbonGroupTitle(Group) = 'Lesezeichen') and not FShowPDFTools) or
         ((RibbonGroupTitle(Group) = 'Vergleichen') and not FShowPDFTools)) then Continue;
      Inc(FullWidth, Group.Width + RB_GROUP_GAP);
    end;
  Overflow := not FCollapsed and (FullWidth > FContent.ClientWidth);
  Available := FContent.ClientWidth;
  if Overflow then Dec(Available, ArrowWidth + 4);
  X := 4;
  OutOfSpace := False;
  for I := 0 to Page.ControlCount - 1 do
    if Page.Controls[I] is TPanel then
    begin
      Group := TPanel(Page.Controls[I]);
      if (FActiveTab = 1) and (((RibbonGroupTitle(Group) = 'Bilder') and not FShowImageTools) or
         ((RibbonGroupTitle(Group) = 'Lesezeichen') and not FShowPDFTools) or
         ((RibbonGroupTitle(Group) = 'Vergleichen') and not FShowPDFTools)) then
      begin
        Group.Visible := False;
        Continue;
      end;
      // Gruppenreihenfolge beibehalten: Ab dem ersten Überlauf alle folgenden Gruppen ausblenden.
      if not OutOfSpace and (X + Group.Width <= Available) then
      begin
        if Group.Left <> X then Group.Left := X;
        if not Group.Visible then Group.Visible := True;
        Inc(X, Group.Width + RB_GROUP_GAP);
      end
      else
      begin
        OutOfSpace := True;
        if Group.Visible then Group.Visible := False;
      end;
    end;
  if FScrollBack.Visible then FScrollBack.Visible := False;
  if FScrollForward.Visible <> Overflow then
  begin
    FScrollForward.Visible := Overflow;
    if Overflow then FScrollForward.BringToFront;
  end;
  if Overflow then
    FScrollForward.SetBounds(FContent.ClientWidth - ArrowWidth, 0,
      ArrowWidth, FContent.ClientHeight);
end;

procedure TFreePDFVCLRibbon.OverflowCommand(Sender: TObject);
var
  Item: TMenuItem;
  Value: string;
  C: TControl;
begin
  if not (Sender is TMenuItem) then Exit;
  Item := TMenuItem(Sender);
  if not Assigned(FOnCommand) then Exit;
  C := FindCommand(Item.Tag);
  if (C <> nil) and not C.Enabled then Exit;
  Value := Item.Hint;
  if (Item.Tag = 115) and (Value = '') then
  begin FOnCommand(Self,115,'Ganze Seite'); Exit; end;
  case Item.Tag of
    248: begin FOnCommand(Self,115,'Ganze Seite'); Exit; end;
    249: begin FOnCommand(Self,115,'Seitenbreite'); Exit; end;
    250: begin FOnCommand(Self,115,'Seitenhöhe'); Exit; end;
  end;
  if (C is TEdit) then
  begin
    Value := TEdit(C).Text;
    if not InputQuery(Item.Caption, Item.Caption, Value) then Exit;
  end;
  FOnCommand(Self, Item.Tag, Value);
end;

// Menüsymbole aus denselben eingebetteten Tabler-Ressourcen wie das Ribbon erzeugen.
// Die Menüsymbolliste erst beim Öffnen des Überlaufmenüs neu erstellen,
// damit Aktivierungszustand, Design und Monitor-DPI aktuell sind. Keine externen Symboldateien.
function TFreePDFVCLRibbon.AddOverflowIcon(CommandId: Integer;
  Enabled: Boolean): Integer;
var
  Source, Scaled: Vcl.Graphics.TBitmap;
  FileName: string;
  IconSize: Integer;
begin
  Result := -1;
  if CommandId <= 0 then Exit;
  FileName := ResolveIconFile(CommandId, False, Enabled);
  if FileName = '' then Exit;
  // Kontextmenüs verwenden den Windows-Menühintergrund statt des Ribbon-Hintergrunds.
  // Bei dunklem Ribbon wählt ResolveIconFile weiße Symbole (_W), die im
  // meist hellen nativen Kontextmenü bei aktiven Befehlen unsichtbar werden.
  // Für aktive Menüeinträge das eingebettete schwarze Symbol verwenden;
  // das graue Symbol (_D) für deaktivierte Einträge unverändert lassen.
  if Enabled and (Length(FileName) >= 6) and
     SameText(Copy(FileName, Length(FileName) - 5, 6), '_W.bmp') then
  begin
    if FindResource(HInstance, PChar(UpperCase(
      ChangeFileExt(ExtractFileName(
        Copy(FileName, 1, Length(FileName) - 6) + '.bmp'), ''))),
      RT_RCDATA) <> 0 then
      FileName := Copy(FileName, 1, Length(FileName) - 6) + '.bmp';
  end;
  Source := Vcl.Graphics.TBitmap.Create;
  try
    // Nicht aus dem Dateisystem laden; alle Symbole sind in der portablen EXE enthalten.
    if (CommandId = 261) or (CommandId in [135,137,146,177,181,182,183,184,217,226,227,233]) then
    begin
      if Enabled then DrawFeedbackGlyph(Source, CommandId, clBlack)
      else DrawFeedbackGlyph(Source, CommandId, clGrayText);
    end
    else if not LoadEmbeddedRibbonBitmap(Source, FileName) then Exit;
    IconSize := FOverflowImages.Width;
    Scaled := Vcl.Graphics.TBitmap.Create;
    try
      Scaled.PixelFormat := pf24bit;
      Scaled.SetSize(IconSize, IconSize);
      Scaled.Canvas.Brush.Color := clFuchsia;
      Scaled.Canvas.FillRect(Rect(0, 0, IconSize, IconSize));
      Scaled.Canvas.StretchDraw(Rect(0, 0, IconSize, IconSize), Source);
      Scaled.TransparentMode := tmFixed;
      Scaled.TransparentColor := clFuchsia;
      Scaled.Transparent := True;
      Result := FOverflowImages.AddMasked(Scaled, clFuchsia);
    finally
      Scaled.Free;
    end;
  finally
    Source.Free;
  end;
end;

procedure TFreePDFVCLRibbon.PrepareDesignPreviews;
var
  D, I, X, Y: Integer;
  B: Vcl.Graphics.TBitmap;
  BackColor, RibbonColor, AccentColor, TextColor: TColor;
  procedure Fill(L, T, R, Bottom: Integer; AColor: TColor);
  begin
    B.Canvas.Brush.Color := AColor;
    B.Canvas.FillRect(Rect(MulDiv(L,D,192), MulDiv(T,D,192),
      MulDiv(R,D,192), MulDiv(Bottom,D,192)));
  end;
begin
  D := CurrentPPI;
  if D <= 0 then D := 96;
  if (FDesignPreviewPPI = D) and (FDesignPreviews[153] <> nil) then Exit;
  FDesignPreviewPPI := 0;
  for I := Low(FDesignPreviews) to High(FDesignPreviews) do
  begin
    // Farben entsprechend ApplyViewerDesign und ApplyVCLRibbonDesign.
    case I of
      154: begin BackColor := RGB(229,236,246); RibbonColor := RGB(225,232,241); AccentColor := RGB(93,151,217); TextColor := RGB(35,48,65); end;
      155: begin BackColor := RGB(192,192,192); RibbonColor := RGB(192,192,192); AccentColor := RGB(115,155,198); TextColor := RGB(30,30,30); end;
      156: begin BackColor := RGB(220,233,247); RibbonColor := RGB(190,214,237); AccentColor := RGB(61,125,198); TextColor := RGB(24,55,88); end;
      157: begin BackColor := RGB(231,234,237); RibbonColor := RGB(216,221,225); AccentColor := RGB(155,169,181); TextColor := RGB(49,57,65); end;
    else
      begin BackColor := clBtnFace; RibbonColor := RGB(238,240,244); AccentColor := RGB(119,162,212); TextColor := RGB(38,43,52); end;
    end;
    if FDesignPreviews[I] = nil then FDesignPreviews[I] := Vcl.Graphics.TBitmap.Create;
    B := FDesignPreviews[I];
    B.PixelFormat := pf24bit;
    B.SetSize(MulDiv(36,D,96), MulDiv(24,D,96));
    Fill(0,0,72,48,RGB(120,130,140));
    Fill(1,1,71,47,BackColor);
    Fill(1,1,71,7,AccentColor);
    Fill(1,7,71,20,RibbonColor);
    for X := 0 to 6 do
    begin
      Fill(5+X*9,9,10+X*9,14,TextColor);
      Fill(4+X*9,16,11+X*9,17,TextColor);
    end;
    Fill(1,20,20,47,RibbonColor);
    Fill(20,20,21,47,RGB(150,160,170));
    Fill(4,22,17,34,AccentColor);
    Fill(6,23,15,33,clWhite);
    Fill(6,36,15,45,clWhite);
    Fill(32,23,60,45,RGB(150,160,170));
    Fill(31,22,59,44,clWhite);
    for Y := 0 to 3 do
      Fill(35,27+Y*4,55,28+Y*4,RGB(180,185,190));
  end;
  FDesignPreviewPPI := D;
end;

procedure TFreePDFVCLRibbon.DesignMeasureItem(Sender: TObject;
  ACanvas: TCanvas; var Width, Height: Integer);
var D: Integer;
begin
  D := CurrentPPI;
  Width := ACanvas.TextWidth(TMenuItem(Sender).Caption) + MulDiv(64,D,96);
  Height := Max(MulDiv(28,D,96), ACanvas.TextHeight('Ag') + MulDiv(4,D,96));
end;

procedure TFreePDFVCLRibbon.DesignDrawItem(Sender: TObject;
  ACanvas: TCanvas; ARect: TRect; Selected: Boolean);
var
  D, X, Y, S: Integer;
  Item: TMenuItem;
  B: Vcl.Graphics.TBitmap;
  R: TRect;
  BackColor, TextColor: TColor;
begin
  Item := TMenuItem(Sender);
  D := CurrentPPI;
  PrepareDesignPreviews;
  B := FDesignPreviews[Item.Tag];
  BackColor := FThemeBackground;
  TextColor := FThemeText;
  if Selected then
  begin
    BackColor := clHighlight;
    TextColor := clHighlightText;
  end;
  if not Item.Enabled then TextColor := clGrayText;
  ACanvas.Brush.Style := bsSolid;
  ACanvas.Brush.Color := BackColor;
  ACanvas.FillRect(ARect);
  X := ARect.Left + MulDiv(4,D,96);
  Y := ARect.Top + (ARect.Bottom - ARect.Top - B.Height) div 2;
  ACanvas.Draw(X,Y,B);
  R := ARect;
  R.Left := X + B.Width + MulDiv(6,D,96);
  Dec(R.Right, MulDiv(18,D,96));
  ACanvas.Font.Color := TextColor;
  ACanvas.Font.Style := [];
  ACanvas.Brush.Style := bsClear;
  DrawText(ACanvas.Handle, PChar(Item.Caption), Length(Item.Caption), R,
    DT_LEFT or DT_VCENTER or DT_SINGLELINE or DT_HIDEPREFIX);
  if Item.Checked then
  begin
    S := Max(1,MulDiv(2,D,96));
    X := ARect.Right - MulDiv(16,D,96);
    Y := (ARect.Top + ARect.Bottom) div 2;
    ACanvas.Pen.Color := TextColor;
    ACanvas.Pen.Width := S;
    ACanvas.MoveTo(X,Y);
    ACanvas.LineTo(X+MulDiv(4,D,96),Y+MulDiv(4,D,96));
    ACanvas.LineTo(X+MulDiv(12,D,96),Y-MulDiv(5,D,96));
    ACanvas.Pen.Width := 1;
  end;
  ACanvas.Brush.Style := bsSolid;
end;

procedure TFreePDFVCLRibbon.AddDesignMenuItems(ParentItem: TMenuItem);
const
  IDs: array[0..4] of Integer = (153, 154, 156, 155, 157);
  Names: array[0..4] of string = ('Standard', 'Modern Hell', 'Klassisch Blau',
    'Klassisch Grau', 'Eisgrau');
var
  I: Integer;
  Item: TMenuItem;
begin
  for I := Low(IDs) to High(IDs) do
  begin
    Item := TMenuItem.Create(ParentItem);
    if IDs[I] = 153 then Item.Caption := 'Standard'
    else Item.Caption := DisplayCaption(IDs[I], Names[I]);
    Item.Tag := IDs[I];
    Item.Checked := IDs[I] = FSelectedDesign;
    Item.OnClick := DesignMenuClick;
    Item.OnMeasureItem := DesignMeasureItem;
    Item.OnDrawItem := DesignDrawItem;
    ParentItem.Add(Item);
  end;
end;

procedure TFreePDFVCLRibbon.DesignMenuClick(Sender: TObject);
var C: TControl;
begin
  C := FindCommand(153);
  if (C = nil) or not C.Enabled then Exit;
  if (Sender is TMenuItem) and Assigned(FOnCommand) then
    FOnCommand(Self, TMenuItem(Sender).Tag, '');
end;

procedure TFreePDFVCLRibbon.ShowDesignMenu(Sender: TObject);
var P: TPoint; C: TControl;
begin
  if not (Sender is TControl) then Exit;
  C := TControl(Sender);
  if not C.Enabled then Exit;
  FDesignMenu.Items.Clear;
  AddDesignMenuItems(FDesignMenu.Items);
  P := C.ClientToScreen(Point(0, C.Height));
  FDesignMenu.Popup(P.X, P.Y);
end;

procedure TFreePDFVCLRibbon.AddBookmarkMenuItems(ParentItem: TMenuItem);
const
  DE: array[0..1] of string = ('Persönliches Lesezeichen hinzufügen…', 'Persönliche Lesezeichen anzeigen');
  EN: array[0..1] of string = ('Add personal bookmark…', 'Show personal bookmarks');
var I: Integer; Item: TMenuItem;
begin
  for I := Low(DE) to High(DE) do
  begin
    Item := TMenuItem.Create(ParentItem);
    if SameText(PDFLanguage, 'en') then Item.Caption := EN[I] else Item.Caption := DE[I];
    Item.Tag := 246 - I;
    Item.OnClick := OverflowCommand;
    ParentItem.Add(Item);
  end;
end;

procedure TFreePDFVCLRibbon.ShowBookmarkMenu(Sender: TObject);
var C: TControl; P: TPoint;
begin
  if not (Sender is TControl) then Exit;
  C := TControl(Sender);
  if not C.Enabled then Exit;
  FBookmarkMenu.Items.Clear;
  AddBookmarkMenuItems(FBookmarkMenu.Items);
  P := C.ClientToScreen(Point(0, C.Height));
  FBookmarkMenu.Popup(P.X, P.Y);
end;

procedure TFreePDFVCLRibbon.ShowOverflow(Sender: TObject);
var
  Page, Group: TPanel;
  I, J, K: Integer;
  GroupItem, CmdItem, OptionItem: TMenuItem;
  C: TControl;
  CaptionText: string;
  P: TPoint;
begin
  if (FActiveTab < 0) or (FActiveTab >= FPages.Count) then Exit;
  FOverflowMenu.Items.Clear;
  // DPI des Ribbon-Fensters statt des Hauptmonitors verwenden.
  FOverflowImages.Width := Max(16, MulDiv(16, GetDpiForWindow(FContent.Handle), 96));
  FOverflowImages.Height := FOverflowImages.Width;
  FOverflowImages.Clear;
  Page := TPanel(FPages[FActiveTab]);
  for I := 0 to Page.ControlCount - 1 do
  begin
    if not (Page.Controls[I] is TPanel) then Continue;
    Group := TPanel(Page.Controls[I]);
    if (FActiveTab = 1) and (((RibbonGroupTitle(Group) = 'Bilder') and not FShowImageTools) or
       ((RibbonGroupTitle(Group) = 'Lesezeichen') and not FShowPDFTools) or
         ((RibbonGroupTitle(Group) = 'Vergleichen') and not FShowPDFTools)) then Continue;
    if Group.Visible then Continue;
    GroupItem := TMenuItem.Create(FOverflowMenu);
    GroupItem.Caption := RibbonText(RibbonGroupTitle(Group));
    if FActiveTab = 11 then
      for K := 0 to Group.ControlCount - 1 do
        if (Group.Controls[K] is TLabel) and (TLabel(Group.Controls[K]).Align = alBottom) then
          GroupItem.Caption := TLabel(Group.Controls[K]).Caption;
    FOverflowMenu.Items.Add(GroupItem);
    for J := 0 to Group.ControlCount - 1 do
    begin
      C := Group.Controls[J];
      if not ((C is TSpeedButton) or (C is TComboBox) or
        (C is TEdit) or (C is TCheckBox)) then Continue;
      if (C is TSpeedButton) and not C.Visible then Continue;
      CmdItem := TMenuItem.Create(FOverflowMenu);
      CmdItem.Tag := C.Tag;
      CmdItem.Enabled := C.Enabled;
      if C is TSpeedButton then
        CaptionText := TSpeedButton(C).Caption
      else if C is TCheckBox then
      begin
        CaptionText := TCheckBox(C).Caption;
        CmdItem.Checked := TCheckBox(C).Checked;
      end
      else if C is TComboBox then
        CaptionText := TComboBox(C).Hint
      else
        CaptionText := TEdit(C).Hint;
      CaptionText := StringReplace(CaptionText, #13#10, ' ', [rfReplaceAll]);
      if CaptionText = '' then CaptionText := C.Hint;
      if CaptionText = '' then CaptionText := IntToStr(C.Tag);
      CmdItem.Caption := CaptionText;
      if (C.Tag <> 10000) and (C.Tag <> 262) then
        CmdItem.ImageIndex := AddOverflowIcon(C.Tag, C.Enabled);
      if C.Tag = 153 then
      begin
        CmdItem.Caption := RibbonText('Design');
        AddDesignMenuItems(CmdItem);
      end
      else if C.Tag = 245 then
        AddBookmarkMenuItems(CmdItem)
      else if C is TComboBox then
      begin
        for K := 0 to TComboBox(C).Items.Count - 1 do
        begin
          OptionItem := TMenuItem.Create(FOverflowMenu);
          OptionItem.Caption := TComboBox(C).Items[K];
          OptionItem.Hint := RibbonGermanText(TComboBox(C).Items[K]);
          OptionItem.Tag := C.Tag;
          OptionItem.Checked := K = TComboBox(C).ItemIndex;
          OptionItem.OnClick := OverflowCommand;
          CmdItem.Add(OptionItem);
        end;
      end
      else if C.Tag = 10000 then CmdItem.OnClick := ManageFavorites
      else
        CmdItem.OnClick := OverflowCommand;
      GroupItem.Add(CmdItem);
    end;
  end;
  P := FScrollForward.ClientToScreen(Point(0, FScrollForward.Height));
  FOverflowMenu.Popup(P.X, P.Y);
end;

procedure TFreePDFVCLRibbon.UpdateFileTabHint;
var
  TabPanel: TPanel;
  HintText: string;
begin
  if FTabPanels.Count < 7 then Exit;
  TabPanel := TPanel(FTabPanels[6]);
  if RibbonText('Datei') = 'File' then
    HintText := 'Left: File menu / Right: Home'
  else
    HintText := 'Links: Datei-Menü / Rechts: Home';
  TabPanel.Hint := HintText;
  TabPanel.ShowHint := True;
  if (TabPanel.ControlCount > 0) and (TabPanel.Controls[0] is TLabel) then
  begin
    TLabel(TabPanel.Controls[0]).Hint := HintText;
    TLabel(TabPanel.Controls[0]).ShowHint := True;
  end;
end;

procedure TFreePDFVCLRibbon.FileTabMouseUp(Sender: TObject;
  Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  if Button <> mbRight then Exit;
  if Assigned(FOnCommand) then
    FOnCommand(Self, 167, '');
end;

procedure TFreePDFVCLRibbon.TabClick(Sender: TObject);
begin
  if FCollapsed then Collapsed := False;
  ShowTab(TControl(Sender).Tag);
end;

procedure TFreePDFVCLRibbon.ShowTab(Index: Integer);
var I: Integer;
begin
  if (Index < 0) or (Index >= FPages.Count) then Exit;
  for I := 0 to FPages.Count - 1 do
    TPanel(FPages[I]).Visible := I = Index;
  FActiveTab := Index;
  UpdateTabColors;
  UpdateGroupViewport;
end;

procedure TFreePDFVCLRibbon.UpdateTabColors;
var I: Integer; P: TPanel; L: TLabel;
begin
  for I := 0 to FTabPanels.Count - 1 do
  begin
    P := TPanel(FTabPanels[I]);
    if I = FActiveTab then P.Color := FThemeBackground
    else P.Color := FThemeAccent;
    L := TLabel(P.Controls[0]);
    L.Font.Color := FThemeText;
    if I = FActiveTab then L.Font.Style := [fsBold]
    else L.Font.Style := [];
  end;
end;

procedure TFreePDFVCLRibbon.CommandClick(Sender: TObject);
var
  C: TControl;
begin
  if Sender is TLabel then
  begin
    C := FindCommand(TLabel(Sender).Tag);
    if (C <> nil) and not C.Enabled then Exit;
  end;
  if Assigned(FOnCommand) then
    case TControl(Sender).Tag of
      248: FOnCommand(Self,115,'Ganze Seite');
      249: FOnCommand(Self,115,'Seitenbreite');
      250: FOnCommand(Self,115,'Seitenhöhe');
    else FOnCommand(Self, TControl(Sender).Tag, '');
    end;
end;

procedure TFreePDFVCLRibbon.TabPreviewCheckClick(Sender: TObject);
begin
  if FUpdatingTabPreviewCheck then Exit;
  if Assigned(FOnCommand) then
    FOnCommand(Self, 197, '');
end;

procedure TFreePDFVCLRibbon.SetTabPreviewChecked(Value: Boolean);
begin
  if FTabPreviewCheck = nil then Exit;
  FUpdatingTabPreviewCheck := True;
  try
    FTabPreviewCheck.Checked := Value;
  finally
    FUpdatingTabPreviewCheck := False;
  end;
end;

procedure TFreePDFVCLRibbon.UpdateAutoCheckClick(Sender: TObject);
begin
  if FUpdatingAutoCheck then Exit;
  if Assigned(FOnCommand) then FOnCommand(Self, 222, '');
end;

procedure TFreePDFVCLRibbon.SetUpdateAutoChecked(Value: Boolean);
begin
  if FUpdateAutoCheck = nil then Exit;
  FUpdatingAutoCheck := True;
  try
    FUpdateAutoCheck.Checked := Value;
  finally
    FUpdatingAutoCheck := False;
  end;
end;

procedure TFreePDFVCLRibbon.ReleaseNotesCheckClick(Sender: TObject);
begin
  if FUpdatingReleaseNotesCheck then Exit;
  if Assigned(FOnCommand) then FOnCommand(Self, 262, '');
end;

procedure TFreePDFVCLRibbon.SetReleaseNotesChecked(Value: Boolean);
begin
  if FReleaseNotesCheck = nil then Exit;
  FUpdatingReleaseNotesCheck := True;
  try
    FReleaseNotesCheck.Checked := Value;
  finally
    FUpdatingReleaseNotesCheck := False;
  end;
end;

procedure TFreePDFVCLRibbon.FitPageClick(Sender: TObject);
begin
  if (Sender is TControl) and not TControl(Sender).Enabled then Exit;
  // Ein Klick auf Symbol oder Beschriftung passt die Seite an, ohne den
  // Auswahlwert vor der Aktualisierung des Dokuments zu ändern.
  if Assigned(FOnCommand) then
    FOnCommand(Self, 115, 'Ganze Seite');
end;

procedure TFreePDFVCLRibbon.ComboChanged(Sender: TObject);
begin
  if FUpdatingCombos then Exit;
  if TControl(Sender).Tag = 115 then
    SetComboValue(115, TComboBox(Sender).Text);
  if Assigned(FOnCommand) then
    FOnCommand(Self, TControl(Sender).Tag, RibbonGermanText(TComboBox(Sender).Text));
end;

procedure TFreePDFVCLRibbon.BuildCommandIndex;
var I, J, K, Id: Integer; Page, Group: TPanel; C: TControl;
begin
  for I := Low(FCommandIndex) to High(FCommandIndex) do
    FreeAndNil(FCommandIndex[I]);
  // Nur bei geänderter Favoritenkonfiguration neu aufbauen.
  for I := 0 to FPages.Count - 1 do
  begin
    Page := TPanel(FPages[I]);
    for J := 0 to Page.ControlCount - 1 do
      if Page.Controls[J] is TPanel then
      begin
        Group := TPanel(Page.Controls[J]);
        for K := 0 to Group.ControlCount - 1 do
        begin
          C := Group.Controls[K];
          Id := C.Tag;
          if (Id < Low(FCommandIndex)) or (Id > High(FCommandIndex)) then Continue;
          if not ((C is TSpeedButton) or (C is TComboBox) or
            (C is TCheckBox) or (C is TLabel) or (C is TImage)) then Continue;
          if FCommandIndex[Id] = nil then FCommandIndex[Id] := TList.Create;
          FCommandIndex[Id].Add(C);
        end;
      end;
  end;
end;

function TFreePDFVCLRibbon.CommandControls(CommandId: Integer): TList;
begin
  Result := nil;
  if (CommandId >= Low(FCommandIndex)) and (CommandId <= High(FCommandIndex)) then
    Result := FCommandIndex[CommandId];
end;

function TFreePDFVCLRibbon.FindCommand(CommandId: Integer): TControl;
var L: TList; I: Integer; C: TControl;
begin
  Result := nil;
  L := CommandControls(CommandId);
  if L = nil then Exit;
  for I := 0 to L.Count - 1 do
  begin
    C := TControl(L[I]);
    if (C is TComboBox) or ((CommandId <> 115) and (C is TSpeedButton)) then Exit(C);
  end;
end;

procedure TFreePDFVCLRibbon.BeginCommandUpdate;
begin
  Inc(FUpdateDepth);
end;

procedure TFreePDFVCLRibbon.EndCommandUpdate;
var Widths, Viewport: Boolean;
begin
  if FUpdateDepth = 0 then Exit;
  Dec(FUpdateDepth);
  if FUpdateDepth <> 0 then Exit;
  Widths := FWidthsPending;
  Viewport := FViewportPending;
  FWidthsPending := False;
  FViewportPending := False;
  if Widths then FitRibbonWidths;
  if Widths or Viewport then UpdateGroupViewport;
end;

procedure TFreePDFVCLRibbon.ApplyPalette(Background, TextColor, Accent: TColor);
var I, J, K: Integer; Page, Group: TPanel;
begin
  if (FThemeBackground = Background) and (FThemeText = TextColor) and
     (FThemeAccent = Accent) then Exit;
  FThemeBackground := Background;
  FThemeText := TextColor;
  FThemeAccent := Accent;
  Color := Background;
  FTabs.Color := Accent;
  FCollapseButton.SetPalette(TextColor, Background);
  FContent.Color := Background;
  for I := 0 to FPages.Count - 1 do
  begin
    Page := TPanel(FPages[I]);
    Page.Color := Background;
    for J := 0 to Page.ControlCount - 1 do
      if Page.Controls[J] is TPanel then
      begin
        Group := TPanel(Page.Controls[J]);
        Group.Color := Background;
        for K := 0 to Group.ControlCount - 1 do
        begin
          if Group.Controls[K] is TLabel then
            TLabel(Group.Controls[K]).Font.Color := TextColor;
          if Group.Controls[K] is TRibbonGroupCaption then
            Group.Controls[K].Invalidate;
          if Group.Controls[K] is TRibbonGroupDivider then
            TRibbonGroupDivider(Group.Controls[K]).SetInk(TextColor);
          if Group.Controls[K] is TCheckBox then
            TCheckBox(Group.Controls[K]).Font.Color := TextColor;
          if Group.Controls[K] is TSpeedButton then
            begin
              TSpeedButton(Group.Controls[K]).Font.Color := TextColor;
              if TSpeedButton(Group.Controls[K]).Tag = 223 then
              begin
                // Den anklickbaren Aktualisierungsbefehl stets mit gut lesbarer,
                // kontrastreicher Beschriftung statt deaktiviert wirkendem Grau zeichnen.
                if (GetRValue(ColorToRGB(Background)) * 299 +
                    GetGValue(ColorToRGB(Background)) * 587 +
                    GetBValue(ColorToRGB(Background)) * 114) >= 128000 then
                  TSpeedButton(Group.Controls[K]).Font.Color := clBlack
                else
                  TSpeedButton(Group.Controls[K]).Font.Color := clWhite;
              end;
            end;
        end;
      end;
  end;
  UpdateTabColors;
  RefreshCommandIcons;
end;

procedure TFreePDFVCLRibbon.SetStandaloneOptionsVisible(Visible: Boolean);
var I, J: Integer; P, G: TPanel; C: TControl; Changed: Boolean;
begin
  if FPages.Count <= 10 then Exit;
  P := TPanel(FPages[10]);
  for I := 0 to P.ControlCount - 1 do
    if P.Controls[I] is TPanel then
    begin
      G := TPanel(P.Controls[I]);
      if RibbonGroupTitle(G) = 'Allgemein' then
      begin
        Changed := False;
        for J := 0 to G.ControlCount - 1 do
        begin
          C := G.Controls[J];
          if (C.Tag in [225, 226, 228]) and (C.Visible <> Visible) then
          begin
            C.Visible := Visible;
            Changed := True;
          end;
        end;
        if Changed then
        begin
          FitRibbonWidths;
          UpdateGroupViewport;
        end;
        Exit;
      end;
    end;
end;

procedure TFreePDFVCLRibbon.SetMeasurementUnit(UnitIndex: Integer);
var I: Integer;
begin
  for I := 181 to 183 do SetCommandSelected(I, I = 181 + UnitIndex);
end;

procedure TFreePDFVCLRibbon.SetSelectedDesign(DesignCommandId: Integer);
begin
  FSelectedDesign := DesignCommandId;
end;

procedure TFreePDFVCLRibbon.SetCommandSelected(CommandId: Integer; Selected: Boolean);
var L: TList; I: Integer; C: TControl;
begin
  L := CommandControls(CommandId);
  if L = nil then Exit;
  for I := 0 to L.Count - 1 do
  begin
    C := TControl(L[I]);
    if C is TRibbonSpeedButton then TRibbonSpeedButton(C).SetUnitSelected(Selected);
  end;
end;

procedure TFreePDFVCLRibbon.SetCommandChecked(CommandId: Integer; Checked: Boolean);
var
  C: TControl;
  BaseText, NewText: string; N: Integer;
  Changed: Boolean;
  Fav: TRibbonSpeedButton;
begin
  C := FindCommand(CommandId);
  if not (C is TSpeedButton) then Exit;
  case CommandId of
    225: BaseText := 'Mit Windows starten';
    226: BaseText := 'Beim Start minimieren';
    240: BaseText := 'Erneute Nachfrage';
    241: BaseText := 'Automatisch wiederherstellen';
    242: BaseText := 'Startseite ohne Nachfrage';
    227: BaseText := 'Beim Schließen in den Infobereich';
  else
    Exit;
  end;
  if Checked then
    NewText := '✓ ' + RibbonText(BaseText)
  else
    NewText := RibbonText(BaseText);
  Changed := TSpeedButton(C).Caption <> NewText;
  if Changed then TSpeedButton(C).Caption := NewText;
  if (CommandControls(CommandId) <> nil) then
    for N := 0 to CommandControls(CommandId).Count - 1 do
      if (TObject(CommandControls(CommandId)[N]) is TRibbonSpeedButton) and
         (TControl(CommandControls(CommandId)[N]).Parent.Parent = TPanel(FPages[11])) then
      begin
        Fav := TRibbonSpeedButton(CommandControls(CommandId)[N]);
        if Fav.Caption <> NewText then
        begin
          Fav.Caption := NewText;
          Changed := True;
        end;
      end;
  // Nur bei echter Änderung neu messen, nie im unveränderten Statustakt.
  // Begin/EndCommandUpdate fasst die Änderungen eines Statuslaufs zusammen.
  if Changed then
  begin
    FitRibbonWidths;
    UpdateGroupViewport;
  end;
end;

procedure TFreePDFVCLRibbon.SetCommandText(CommandId: Integer; const ACaption, AHint: string);
var
  C: TControl; N: Integer; B: TRibbonSpeedButton;
begin
  C := FindCommand(CommandId);
  if C is TSpeedButton then
  begin
    // Statusaktualisierungen sollen unveränderte Symbole nicht erneut zeichnen.
    if TSpeedButton(C).Caption <> RibbonText(ACaption) then
    begin
      TSpeedButton(C).Caption := RibbonText(ACaption);
      if (CommandId = 215) or (CommandId = 216) or (CommandId = 217) then
        LoadGlyph(TSpeedButton(C), CommandId);
      FitRibbonWidths;
      UpdateGroupViewport;
    end;
    if CommandId = 217 then
      TSpeedButton(C).Hint := DetailedRibbonHint(CommandId)
    else if TSpeedButton(C).Hint <> RibbonText(AHint) + '.' then
      TSpeedButton(C).Hint := RibbonText(AHint) + '.';
    if CommandControls(CommandId) <> nil then
      for N := 0 to CommandControls(CommandId).Count - 1 do
        if TObject(CommandControls(CommandId)[N]) is TRibbonSpeedButton then
        begin
          B := TRibbonSpeedButton(CommandControls(CommandId)[N]);
          if (B = C) or (B.Parent.Parent <> TPanel(FPages[11])) then Continue;
          if B.Caption <> TSpeedButton(C).Caption then
          begin
            B.Caption := TSpeedButton(C).Caption;
            LoadGlyph(B, CommandId);
          end;
          B.Hint := TSpeedButton(C).Hint;
        end;
  end;
end;

procedure TFreePDFVCLRibbon.RefreshLanguage;
var
  I, J, K, W: Integer;
  P, G, TP: TPanel;
  L: TLabel;
  C: TControl;
  German: string;
begin
  for I := 0 to FTabPanels.Count - 1 do
  begin
    TP := TPanel(FTabPanels[I]);
    if TP.ControlCount > 0 then
    begin
      L := TLabel(TP.Controls[0]);
      German := RibbonGermanText(L.Caption);
      L.Caption := RibbonText(German);
      W := Max(64, Length(L.Caption) * 7 + 18);
      TP.Width := W;
    end;
  end;
  UpdateFileTabHint;
  // Registerkarten nach Änderung der Beschriftungsbreiten neu positionieren.
  W := 4;
  if FTabPanels.Count = 12 then
  begin
    for I := 0 to 10 do
    begin
      case I of
        0: TP := TPanel(FTabPanels[6]);
        1: TP := TPanel(FTabPanels[0]);
        2: TP := TPanel(FTabPanels[1]);
        3: TP := TPanel(FTabPanels[7]);
        4: TP := TPanel(FTabPanels[2]);
        5: TP := TPanel(FTabPanels[9]);
        6: TP := TPanel(FTabPanels[8]);
        7: TP := TPanel(FTabPanels[3]);
        8: TP := TPanel(FTabPanels[4]);
        9: TP := TPanel(FTabPanels[10]);
      else
        TP := TPanel(FTabPanels[5]);
      end;
      TP.Left := W;
      Inc(W, TP.Width + 2);
      if I = 0 then
      begin
        TP := TPanel(FTabPanels[11]);
        TP.Left := W;
        Inc(W, TP.Width + 2);
      end;
    end;
  end;
  for I := 0 to FPages.Count - 2 do
  begin
    P := TPanel(FPages[I]);
    for J := 0 to P.ControlCount - 1 do
      if P.Controls[J] is TPanel then
      begin
        G := TPanel(P.Controls[J]);
        for K := 0 to G.ControlCount - 1 do
        begin
          C := G.Controls[K];
          if C is TLabel then
          begin
            L := TLabel(C);
            if L.Align = alBottom then
              L.Caption := RibbonText(RibbonGermanText(L.Caption))
            else if L.Tag <> 0 then
            begin
              German := RibbonGermanText(L.Caption);
              if L.Tag = 115 then German := 'Seite anpassen';
              L.Caption := RibbonText(German);
            end;
          end
          else if C is TSpeedButton then
          begin
            German := RibbonGermanText(TSpeedButton(C).Caption);
            if TSpeedButton(C).Tag = 215 then
            begin
              if (German = 'Einzelansicht') or (German = 'Doppelansicht') then
                TSpeedButton(C).Caption := RibbonText(German);
            end
            else if TSpeedButton(C).Tag = 216 then
              TSpeedButton(C).Caption := RibbonText(German)
            else if TSpeedButton(C).Tag = 217 then
              TSpeedButton(C).Caption := RibbonText(German)
            else if RibbonCompactGroup(I, RibbonGroupTitle(G)) then
              TSpeedButton(C).Caption := RibbonText(German)
            else
              TSpeedButton(C).Caption := DisplayCaption(TSpeedButton(C).Tag, German);
            if TSpeedButton(C).Tag = 223 then
            begin
              TSpeedButton(C).Enabled := True;
              if (GetRValue(ColorToRGB(FThemeBackground)) * 299 +
          GetGValue(ColorToRGB(FThemeBackground)) * 587 +
          GetBValue(ColorToRGB(FThemeBackground)) * 114) >= 128000 then
        TSpeedButton(C).Font.Color := clBlack
      else
        TSpeedButton(C).Font.Color := clWhite;
              if SameText(PDFLanguage, 'en') then
                TSpeedButton(C).Hint := 'Check for updates now'
              else TSpeedButton(C).Hint := 'Jetzt nach Updates suchen';
            end
            else if TSpeedButton(C).Tag = 108 then
            begin
              if SameText(PDFLanguage, 'en') then
                TSpeedButton(C).Hint := 'Open the workspace manager to search, load, rename or delete saved workspaces.'
              else
                TSpeedButton(C).Hint := 'Arbeitsbereiche öffnen, suchen, laden, umbenennen oder löschen.';
            end
            else if TSpeedButton(C).Tag = 229 then
            begin
              if SameText(PDFLanguage, 'en') then
                TSpeedButton(C).Hint := 'Edit existing PDF objects in the current document.'
              else
                TSpeedButton(C).Hint := 'Vorhandene PDF-Objekte im aktuellen Dokument bearbeiten.';
            end
            else if TSpeedButton(C).Tag = 149 then
              TSpeedButton(C).Hint := RibbonText('Funktionsübersicht (F1)')
            else
              TSpeedButton(C).Hint := RibbonText(RibbonGermanText(TSpeedButton(C).Hint));
            if DetailedRibbonHint(TSpeedButton(C).Tag) <> '' then
              TSpeedButton(C).Hint := DetailedRibbonHint(TSpeedButton(C).Tag);
          end
          else if C is TComboBox then
          begin
            if TComboBox(C).Tag in [115, 243, 244, 255] then
            begin
              if TComboBox(C).Tag = 115 then TComboBox(C).Hint := DetailedRibbonHint(115)
              else if TComboBox(C).Tag = 244 then TComboBox(C).Hint := RibbonText('Standardlayout')
              else if TComboBox(C).Tag = 255 then TComboBox(C).Hint := RibbonText('Standardseitenanzeige')
              else TComboBox(C).Hint := RibbonText('Standardvergrößerung');
              for W := 0 to TComboBox(C).Items.Count - 1 do
                TComboBox(C).Items[W] := RibbonText(RibbonGermanText(TComboBox(C).Items[W]));
            end;
          end;
        end;
      end;
  end;
  PostMessage(Handle, WM_APP + 531, 0, 0);
  if FUpdateAutoCheck <> nil then
  begin
    if SameText(PDFLanguage, 'en') then
    begin
      FUpdateAutoCheck.Caption := 'Check weekly';
      FUpdateAutoCheck.Hint := 'Automatically check for updates every week.';
    end
    else
    begin
      FUpdateAutoCheck.Caption := 'Wöchentlich prüfen';
      FUpdateAutoCheck.Hint := 'Automatisch einmal pro Woche nach Updates suchen.';
    end;
  end;
  if FReleaseNotesCheck <> nil then
  begin
    if SameText(PDFLanguage, 'en') then
      FReleaseNotesCheck.Caption := 'Show startup notice'
    else
      FReleaseNotesCheck.Caption := 'Starthinweis anzeigen';
    FReleaseNotesCheck.Hint := DetailedRibbonHint(262);
  end;
  if FTabPreviewCheck <> nil then
  begin
    FTabPreviewCheck.Caption := RibbonText('Registerkartenvorschau anzeigen');
    if SameText(PDFLanguage, 'en') then
    FTabPreviewCheck.Hint := 'Show a preview when you move the pointer over a PDF tab.'
  else
    FTabPreviewCheck.Hint := 'Zeigt eine Vorschau, wenn Sie mit der Maus über eine PDF-Registerkarte fahren.';
  FTabPreviewCheck.ShowHint := True;
  end;
  FCollapseButton.Hint := RibbonText('Ribbon ein-/ausklappen');
  FScrollBack.Hint := RibbonText('Ribbon-Gruppen nach links');
  FScrollForward.Hint := 'Weitere Befehle / More commands';
  if FPageEdit <> nil then
  begin
    FPageEdit.Hint := RibbonText('Seitennummer eingeben und Enter drücken');
    if not FPageEdit.Focused then
      if SameText(PDFLanguage, 'en') then FPageEdit.Text := 'Page – of –'
      else FPageEdit.Text := 'Seite – von –';
  end;
  FitRibbonWidths;
  UpdateGroupViewport;
end;

procedure TFreePDFVCLRibbon.SetCommandOrange(CommandId: Integer; Active: Boolean);
var L: TList; I: Integer; C: TControl;
begin
  L := CommandControls(CommandId);
  if L = nil then Exit;
  for I := 0 to L.Count - 1 do
  begin
    C := TControl(L[I]);
    if C is TRibbonSpeedButton then TRibbonSpeedButton(C).SetOrangeActive(Active);
  end;
end;

procedure TFreePDFVCLRibbon.SetCommandEnabled(CommandId: Integer; Enabled: Boolean);
var L: TList; I: Integer; C: TControl;
begin
  if CommandId = 115 then
  begin
    SetCommandEnabled(248,Enabled);
    SetCommandEnabled(249,Enabled);
    SetCommandEnabled(250,Enabled);
  end;
  // Mehrfach vorhandene Befehle ohne Durchsuchen aller Gruppen synchron halten.
  L := CommandControls(CommandId);
  if L = nil then Exit;
  for I := 0 to L.Count - 1 do
  begin
    C := TControl(L[I]);
    if ((C is TSpeedButton) or (C is TComboBox) or (C is TCheckBox) or
      ((CommandId = 115) and ((C is TLabel) or (C is TImage)))) and
      (C.Enabled <> Enabled) then
    begin
      C.Enabled := Enabled;
      if C is TSpeedButton then LoadGlyph(TSpeedButton(C), CommandId)
      else if C is TImage then
        DrawFitPageIcon(TImage(C).Picture.Bitmap, FThemeBackground);
    end;
  end;
end;

procedure TFreePDFVCLRibbon.SetComboValue(CommandId: Integer; const Value: string);
var L: TList; I, N: Integer; Combo: TComboBox;
begin
  L := CommandControls(CommandId);
  if L = nil then Exit;
  FUpdatingCombos := True;
  try
    for I := 0 to L.Count-1 do
      if TObject(L[I]) is TComboBox then
      begin
        Combo := TComboBox(L[I]);
        N := Combo.Items.IndexOf(Value);
        if (CommandId = 115) and (N < 0) and SameText(Value, 'Seite anpassen') then
          N := Combo.Items.IndexOf(RibbonText('Ganze Seite'));
        if not Combo.DroppedDown and (Combo.ItemIndex <> N) then Combo.ItemIndex := N;
      end;
  finally
    FUpdatingCombos := False;
  end;
end;

procedure TFreePDFVCLRibbon.SetComboItems(CommandId: Integer;
  const Values: array of string);
var L: TList; Combo: TComboBox; I, J: Integer;
begin
  L := CommandControls(CommandId);
  if L = nil then Exit;
  FUpdatingCombos := True;
  try
    for J := 0 to L.Count-1 do
      if TObject(L[J]) is TComboBox then
      begin
        Combo := TComboBox(L[J]);
        Combo.Items.BeginUpdate;
        try
          Combo.Items.Clear;
          for I := Low(Values) to High(Values) do Combo.Items.Add(Values[I]);
        finally Combo.Items.EndUpdate; end;
      end;
  finally FUpdatingCombos := False; end;
end;

procedure TFreePDFVCLRibbon.SetDocumentTools(AImage, APDF: Boolean);
begin
  if (FShowImageTools = AImage) and (FShowPDFTools = APDF) then Exit;
  FShowImageTools := AImage;
  FShowPDFTools := APDF;
  UpdateGroupViewport;
end;

procedure TFreePDFVCLRibbon.SelectTab(Index: Integer);
begin
  if (Index = 1) and FFavoriteDefault then Index := 11;
  ShowTab(Index);
end;

function TFreePDFVCLRibbon.ActiveTabIndex: Integer;
begin
  Result := FActiveTab;
end;


procedure TFreePDFVCLRibbon.SetCollapsed(Value: Boolean);
var
  Host: TWinControl;
begin
  if (FCollapsed = Value) or FChangingCollapseLayout then Exit;
  Host := Parent;
  // Eine gemeinsame Transaktion für Höhenwechsel und Dokument-Viewport.
  // Der Empfänger beendet die Zeichensperre auch bei einem Layoutfehler.
  FChangingCollapseLayout := True;
  try
    if Assigned(FOnCollapseChanging) then FOnCollapseChanging(Self);
    if Host <> nil then Host.DisableAlign;
    try
      DisableAlign;
      try
        FCollapsed := Value;
        if Value then FContent.Visible := False;
        if Value then Height := FTabs.Height
        else Height := ExpandedRibbonHeight;
        if not Value then FContent.Visible := True;
        if FCollapseButton <> nil then
          FCollapseButton.SetExpanded(not Value);
      finally
        EnableAlign;
      end;
      UpdateGroupViewport;
    finally
      if Host <> nil then Host.EnableAlign;
    end;
  finally
    FChangingCollapseLayout := False;
    if Assigned(FOnCollapseFinished) then FOnCollapseFinished(Self);
  end;
  if Assigned(FOnCollapseChanged) then FOnCollapseChanged(Self);
end;

procedure TFreePDFVCLRibbon.CollapseClick(Sender: TObject);
begin
  Collapsed := not Collapsed;
end;

procedure TFreePDFVCLRibbon.TabDoubleClick(Sender: TObject);
begin
  Collapsed := not Collapsed;
end;

procedure TFreePDFVCLRibbon.PageStatusTick(Sender: TObject);
begin
  if FLayoutReady and (Parent <> nil) and HandleAllocated then
    if FMeasuredPPI <> Parent.CurrentPPI then
    begin
      ApplyFourKGeometry;
      if FMeasuredPPI <> Parent.CurrentPPI then FitRibbonWidths;
      UpdateGroupViewport;
    end;
  if Visible and (not Collapsed) and Assigned(FOnCommand) then
    FOnCommand(Self, 213, '');
end;

procedure TFreePDFVCLRibbon.SetZoomPercent(APercent: Integer; AEnabled: Boolean;
  AViewMode: Integer);
var
  S: string;
  C: TControl;
  Combo: TComboBox;
begin
  if AEnabled and (AViewMode in [0, 1, 2, 3, 4]) then
  begin
    C := FindCommand(115);
    if C is TComboBox then
    begin
      Combo := TComboBox(C);
      if AViewMode in [2, 3] then
      begin
        AViewMode := Combo.Items.IndexOf(IntToStr(APercent) + ' %');
        if AViewMode < 0 then
          if APercent = 100 then AViewMode := 2 else AViewMode := 3;
      end;
      if (AViewMode >= 0) and (AViewMode < Combo.Items.Count) then
        SetComboValue(115, Combo.Items[AViewMode]);
    end;
  end;
  if not AEnabled then SetComboValue(115, '');
  if FZoomEdit = nil then Exit;
  FZoomEdit.Enabled := AEnabled;
  if not AEnabled then S := '–'
  else S := IntToStr(APercent) + '%';
  // Benutzereingabe bei fokussiertem Eingabefeld nicht überschreiben.
  if not FZoomEdit.Focused and (FZoomEdit.Text <> S) then
    FZoomEdit.Text := S;
end;

procedure TFreePDFVCLRibbon.ZoomEditKeyDown(Sender: TObject;
  var Key: Word; Shift: TShiftState);
var
  S: string;
  N: Integer;
begin
  if Key = VK_RETURN then
  begin
    S := Trim(FZoomEdit.Text);
    S := StringReplace(S, '%', '', [rfReplaceAll]);
    S := Trim(S);
    if TryStrToInt(S, N) and (N >= 8) and (N <= PDFMaxZoomPercent) and
       Assigned(FOnCommand) then
      FOnCommand(Self, 221, IntToStr(N));
    // Fokus entfernen, damit die nächste Statusaktualisierung den tatsächlichen PDF-Zoom anzeigt.
    if FPageEdit <> nil then FPageEdit.SetFocus;
    Key := 0;
  end
  else if Key = VK_ESCAPE then
  begin
    if FPageEdit <> nil then FPageEdit.SetFocus;
    Key := 0;
  end;
end;

procedure TFreePDFVCLRibbon.PageEditKeyDown(Sender: TObject;
  var Key: Word; Shift: TShiftState);
var
  N: Integer;
  S: string;
begin
  if Key = VK_RETURN then
  begin
    S := Trim(FPageEdit.Text);
    if Pos(' ', S) > 0 then S := Copy(S, 1, Pos(' ', S) - 1);
    if TryStrToInt(S, N) and (N > 0) and Assigned(FOnCommand) then
    begin
      // Bei Aktualisierung des Seitenstatus durch den Callback hat das Eingabefeld noch den Fokus.
      // Dabei darf die manuell eingegebene Seitenzahl ersetzt werden.
      FPageEditCommitted := True;
      FOnCommand(Self, 212, IntToStr(N));
    end;
    Key := 0;
  end;
end;

procedure TFreePDFVCLRibbon.SetPageStatus(APage, ACount: Integer);
var
  S: string;
begin
  if FPageEdit = nil then Exit;
  FPageEdit.Enabled := ACount > 0;
  if (APage > 0) and (ACount > 0) then
    if SameText(PDFLanguage, 'en') then S := Format('%d of %d', [APage, ACount])
    else S := Format('%d von %d', [APage, ACount])
  else if SameText(PDFLanguage, 'en') then S := 'Page – of –'
  else S := 'Seite – von –';
  // Bei einem tatsächlichen Seitenwechsel die Anzeige auch dann aktualisieren,
  // wenn das Eingabefeld nach einem Klick auf Zurück/Weiter noch den Fokus hat.
  // Timer-Aufrufe ohne Seitenwechsel dürfen die laufende Seiteneingabe nicht überschreiben.
  if (not FPageEdit.Focused) or FPageEditCommitted or
     (APage <> FLastStatusPage) or (ACount <> FLastStatusCount) then
    if FPageEdit.Text <> S then FPageEdit.Text := S;
  FLastStatusPage := APage;
  FLastStatusCount := ACount;
  FPageEditCommitted := False;
end;


function FavText(const DE, EN: string): string;
begin
  if SameText(PDFLanguage, 'en') then Result := EN else Result := DE;
end;

function TFreePDFVCLRibbon.FavoriteOriginal(Id: Integer): TRibbonSpeedButton;
var I,J,K: Integer; P,G: TPanel; C: TControl;
begin
  Result := nil;
  if Id in [248,249,250,251] then Id := 115;
  for I := 0 to 10 do
  begin
    P := TPanel(FPages[I]);
    for J := 0 to P.ControlCount-1 do
      if P.Controls[J] is TPanel then
      begin
        G := TPanel(P.Controls[J]);
        for K := 0 to G.ControlCount-1 do
        begin
          C := G.Controls[K];
          if (C is TRibbonSpeedButton) and (C.Tag = Id) then
            Exit(TRibbonSpeedButton(C));
        end;
      end;
  end;
end;

procedure TFreePDFVCLRibbon.LoadFavorites;
var Ini: TIniFile; I, Id: Integer; Key: string;
begin
  Ini := TIniFile.Create(ViewerIniFileName);
  try
    FFavoriteDefault := Ini.ReadBool('RibbonFavorites','Default',False);
    for I := 0 to Min(199,Ini.ReadInteger('RibbonFavorites','Count',0)-1) do
    begin
      Id := Ini.ReadInteger('RibbonFavorites','Command'+IntToStr(I),0);
      Key := IntToStr(Id);
      if (FavoriteOriginal(Id) <> nil) and (FFavorites.IndexOfName(Key)<0) then
        FFavorites.Add(Key+'='+Ini.ReadString('RibbonFavorites','Group'+IntToStr(I),''));
    end;
  finally Ini.Free; end;
end;

procedure TFreePDFVCLRibbon.SaveFavorites;
var Ini: TIniFile; I: Integer;
begin
  Ini := TIniFile.Create(ViewerIniFileName);
  try
    Ini.WriteBool('RibbonFavorites','Default',FFavoriteDefault);
    Ini.WriteInteger('RibbonFavorites','Count',FFavorites.Count);
    for I := 0 to FFavorites.Count-1 do
    begin
      Ini.WriteString('RibbonFavorites','Command'+IntToStr(I),FFavorites.Names[I]);
      Ini.WriteString('RibbonFavorites','Group'+IntToStr(I),FFavorites.ValueFromIndex[I]);
    end;
  finally Ini.Free; end;
end;

procedure TFreePDFVCLRibbon.RebuildFavorites;
var P,G: TPanel; B,O: TRibbonSpeedButton; I,J,Id,X,H,D,TopGap,CaptionHeight,ButtonHeight: Integer; S,Last: string;
  Combo, OriginalCombo: TComboBox; C: TControl;
  procedure NewGroup(const Title: string);
  var K: Integer;
  begin
    AddGroup(11,Title);
    G := TPanel(P.Controls[P.ControlCount-1]);
    G.Color := FThemeBackground;
    G.Height := H;
    if FFourKGeometryApplied then
      G.Top := MulDiv(RB_GROUP_TOP, RB_4K_CONTENT_SCALE, 100)
    else if FWQHDGeometryApplied then
      G.Top := RB_WQHD_GROUP_TOP;
    for K := 0 to G.ControlCount-1 do
      if G.Controls[K] is TLabel then
      begin
        TLabel(G.Controls[K]).AutoSize := False;
        TLabel(G.Controls[K]).Height := CaptionHeight;
        TLabel(G.Controls[K]).Caption := Title;
        TLabel(G.Controls[K]).Font.Color := FThemeText;
      end;
    X := 5;
  end;
begin
  C := FindCommand(115);
  OriginalCombo := nil;
  if C is TComboBox then OriginalCombo := TComboBox(C);
  P := TPanel(FPages[11]);
  P.DisableAlign;
  try
    while P.ControlCount>0 do
    begin
      G := TPanel(P.Controls[0]);
      while G.ControlCount>0 do G.Controls[0].Free;
      G.Free;
    end;
    D := 96; H := RB_GROUP_HEIGHT; TopGap := RB_ROW_TOP;
    CaptionHeight := RB_GROUP_CAPTION_HEIGHT;
    if FFourKGeometryApplied and (Parent<>nil) then
    begin
      D := Parent.CurrentPPI; H := MulDiv(H,RB_4K_CONTENT_SCALE,100);
      TopGap := MulDiv(TopGap,RB_4K_CONTENT_SCALE,100);
      CaptionHeight := MulDiv(CaptionHeight,RB_4K_CAPTION_SCALE,100);
    end
    else if FWQHDGeometryApplied then
    begin
      H := FWQHDGroupHeight;
      TopGap := RB_WQHD_ROW_TOP;
      CaptionHeight := FWQHDCaptionHeight;
    end;
    // Platz für die Gruppenbeschriftung und einen DPI-abhängigen Abstand unter jedem Befehl reservieren.
    ButtonHeight := RB_LARGE_HEIGHT;
    if FFourKGeometryApplied then
      ButtonHeight := MulDiv(ButtonHeight, RB_4K_CONTENT_SCALE, 100);
    NewGroup(FavText('Favoriten','Favorites'));
    B := TRibbonSpeedButton.Create(Self);
    B.Parent := G; B.Tag := 10000; B.Flat := True;
    B.Font.Name := 'Segoe UI'; B.Font.Size := 8; B.Font.Color := FThemeText;
    B.Caption := FavText('Verwalten...','Manage...');
    B.Layout := blGlyphTop; B.Margin := 7; B.Spacing := 5;
    LoadGlyph(B,10000);
    B.SetBounds(5,TopGap,MulDiv(100,D,96),ButtonHeight); B.OnClick := ManageFavorites;
    G.Width := B.Left+B.Width+5;
    Last := ''; G := nil;
    for I := 0 to FFavorites.Count-1 do
    begin
      Id := StrToIntDef(FFavorites.Names[I],0); O := FavoriteOriginal(Id);
      if O=nil then Continue;
      S := FFavorites.ValueFromIndex[I];
      if S='' then S := FavText('Meine Favoriten','My favorites');
      if (G=nil) or (S<>Last) then begin NewGroup(S); Last := S; end;
      if Id = 251 then
      begin
        if OriginalCombo = nil then Continue;
        Combo := TComboBox.Create(Self);
        Combo.Parent := G; Combo.Tag := 115;
        Combo.Style := csDropDownList;
        Combo.Font.Assign(OriginalCombo.Font);
        Combo.Color := OriginalCombo.Color;
        // Während der Konstruktion hat das Ribbon noch kein Elternfenster.
        // FillZoomCombos füllt beide Auswahlfelder nach der Zuordnung zum Elternsteuerelement.
        if Parent <> nil then
        begin
          Combo.Items.Assign(OriginalCombo.Items);
          Combo.ItemIndex := OriginalCombo.ItemIndex;
        end;
        Combo.DropDownCount := OriginalCombo.DropDownCount;
        Combo.Enabled := OriginalCombo.Enabled;
        Combo.Hint := OriginalCombo.Hint; Combo.ShowHint := True;
        Combo.SetBounds(X, TopGap + Max(0, (ButtonHeight-OriginalCombo.Height) div 2),
          OriginalCombo.Width, OriginalCombo.Height);
        Combo.OnChange := ComboChanged;
        TRibbonComboBoxAccess(Combo).OnMouseUp := FavoriteMouseUp;
        Inc(X, Combo.Width+2); G.Width := X+3;
        Continue;
      end;
      B := TRibbonSpeedButton.Create(Self);
      B.Parent := G; B.Tag := Id; B.Flat := True; B.Layout := blGlyphTop;
      B.Font.Assign(O.Font); B.Caption := O.Caption; B.Hint := O.Hint;
      B.ShowHint := True; B.Enabled := O.Enabled; B.OnClick := O.OnClick;
      case Id of
        248: B.Caption := RibbonText('Ganze Seite');
        249: B.Caption := RibbonText('Seitenbreite');
        250: B.Caption := RibbonText('Seitenhöhe');
      end;
      if Id in [248,249,250] then
      begin B.Hint := B.Caption; B.OnClick := CommandClick; end;
      B.OnMouseUp := FavoriteMouseUp; B.Margin := 7; B.Spacing := 5;
      B.SetBounds(X,TopGap,MulDiv(120,D,96),ButtonHeight);
      B.SetOrangeActive(O.FOrangeActive); B.SetUnitSelected(O.FUnitSelected);
      LoadGlyph(B,Id);
      Inc(X,B.Width+2); G.Width := X+3;
    end;
    BuildCommandIndex;
  finally P.EnableAlign; end;
  LayoutGroups; FitRibbonWidths; UpdateGroupViewport;
end;

procedure TFreePDFVCLRibbon.FavoriteMouseUp(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X,Y: Integer);
var M: TMenuItem; P: TPoint; I: Integer;
  procedure Item(const Caption: string; Action: Integer);
  begin
    M := TMenuItem.Create(FFavoriteMenu); M.Caption := Caption;
    M.Tag := Action; M.OnClick := FavoriteMenuClick; FFavoriteMenu.Items.Add(M);
  end;
begin
  if (Button<>mbRight) or not ((Sender is TRibbonSpeedButton) or
    (Sender is TComboBox)) then Exit;
  FFavoriteSource := TControl(Sender).Tag;
  if (Sender is TComboBox) and (FFavoriteSource = 115) then
    FFavoriteSource := 251;
  if FavoriteOriginal(FFavoriteSource)=nil then Exit;
  I := FFavorites.IndexOfName(IntToStr(FFavoriteSource));
  FFavoriteMenu.Items.Clear;
  if I<0 then Item(FavText('Zu Favoriten hinzufügen','Add to favorites'),1)
  else Item(FavText('Aus Favoriten entfernen','Remove from favorites'),2);
  if I>=0 then Item(FavText('Gruppe ändern...','Change group...'),3);
  Item(FavText('Favoriten verwalten...','Manage favorites...'),4);
  P := TControl(Sender).ClientToScreen(Point(X,Y));
  FFavoriteMenu.Popup(P.X,P.Y);
end;

procedure TFreePDFVCLRibbon.FavoriteMenuClick(Sender: TObject);
var I: Integer; S: string;
begin
  I := FFavorites.IndexOfName(IntToStr(FFavoriteSource));
  case TMenuItem(Sender).Tag of
    1: if (I<0) and (FFavorites.Count<200) then FFavorites.Add(IntToStr(FFavoriteSource)+'=');
    2: if I>=0 then FFavorites.Delete(I);
    3: if I>=0 then
       begin
         S := FFavorites.ValueFromIndex[I];
         if not InputQuery(FavText('Favoritengruppe','Favorite group'),FavText('Gruppenname:','Group name:'),S) then Exit;
         FFavorites.ValueFromIndex[I] := Trim(S);
       end;
    4: begin ManageFavorites(Sender); Exit; end;
    248,249,250,251: begin
      S := IntToStr(TMenuItem(Sender).Tag);
      if (FFavorites.IndexOfName(S)<0) and (FFavorites.Count<200) then
        FFavorites.Add(S+'=');
    end;
  end;
  SaveFavorites; PostMessage(Handle, WM_APP + 531, 0, 0);
end;

procedure TFreePDFVCLRibbon.WMRebuildFavorites(var Message: TMessage);
begin
  RebuildFavorites;
  Message.Result := 0;
end;

procedure TFreePDFVCLRibbon.FavoriteListAction(Sender: TObject);
var I: Integer; S: string;
begin
  I := FFavoriteList.ItemIndex;
  if I<0 then Exit;
  case TControl(Sender).Tag of
    1: FFavorites.Delete(I);
    2: begin
      S := FFavorites.ValueFromIndex[I];
      if not InputQuery(FavText('Favoritengruppe','Favorite group'),FavText('Gruppenname:','Group name:'),S) then Exit;
      FFavorites.ValueFromIndex[I] := Trim(S);
    end;
  end;
  FavoriteListRefresh;
  FFavoriteList.ItemIndex := Min(I,FFavorites.Count-1);
end;

procedure TFreePDFVCLRibbon.FavoriteListRefresh;
var I: Integer; B: TRibbonSpeedButton; S: string;
begin
  FFavoriteList.Items.BeginUpdate;
  try
    FFavoriteList.Clear;
    for I := 0 to FFavorites.Count-1 do
    begin
      B := FavoriteOriginal(StrToIntDef(FFavorites.Names[I],0));
      if B=nil then S := FFavorites.Names[I] else S := StringReplace(B.Caption,#13#10,' ',[rfReplaceAll]);
      case StrToIntDef(FFavorites.Names[I],0) of
        248: S := RibbonText('Ganze Seite');
        249: S := RibbonText('Seitenbreite');
        250: S := RibbonText('Seitenhöhe');
        251: S := FavText('Zoom-Dropdown','Zoom drop-down');
      end;
      if FFavorites.ValueFromIndex[I]<>'' then S := FFavorites.ValueFromIndex[I]+' | '+S;
      FFavoriteList.Items.Add(S);
    end;
  finally FFavoriteList.Items.EndUpdate; end;
end;

procedure TFavoriteReorderList.FinishMove(Commit: Boolean);
var A, B: Integer; WasDragging: Boolean;
begin
  if not FPressed then Exit;
  A := FStart; B := FCurrent; WasDragging := FDragging;
  FPressed := False; FDragging := False;
  if Winapi.Windows.GetCapture = Handle then Winapi.Windows.ReleaseCapture;
  if WasDragging and (A <> B) then
  begin
    if Commit then
    begin
      Items.Move(A, B);
      ItemIndex := B;
      if Assigned(FOnMoved) then FOnMoved(A, B);
    end
    else ItemIndex := A;
  end;
  Invalidate;
end;

procedure TFavoriteReorderList.MovePreview(Y: Integer);
var H, CenterY, Target, OldTop: Integer;
begin
  if not FDragging then
  begin
    if Abs(Y - FDownY) < Max(2, MulDiv(4, CurrentPPI, 96)) then Exit;
    FDragging := True;
  end;
  if Y = FMouseY then Exit;
  FMouseY := Y;
  H := Max(1, ItemHeight);
  OldTop := TopIndex;
  if (Y < H div 2) and (OldTop > 0) then TopIndex := OldTop - 1
  else if (Y > ClientHeight - H div 2) and
    (OldTop + Max(1, ClientHeight div H) < Items.Count) then
    TopIndex := OldTop + 1;
  CenterY := Y - FOffset + H div 2 + TopIndex * H;
  Target := FCurrent;
  // Hysterese: Die Gegenbewegung muss einen eigenen Schwellenwert überschreiten.
  while (Target < Items.Count - 1) and
    (CenterY > Target*H + H div 2 + (2*H) div 3) do Inc(Target);
  while (Target > 0) and
    (CenterY < Target*H + H div 2 - (2*H) div 3) do Dec(Target);
  FCurrent := Target;
  Winapi.Windows.InvalidateRect(Handle, nil, False);
end;

procedure TFavoriteReorderList.ApplySelectionPalette(AColor, AText: TColor);
begin
  FSelectionColor := AColor;
  FSelectionText := AText;
  Style := lbOwnerDrawFixed;
  Canvas.Font.Assign(Font);
  ItemHeight := Max(Canvas.TextHeight('Mg') + MulDiv(6, CurrentPPI, 96), 1);
  OnDrawItem := DrawFavoriteItem;
end;

procedure TFavoriteReorderList.DrawFavoriteItem(Control: TWinControl;
  Index: Integer; Rect: TRect; State: TOwnerDrawState);
var S: string;
begin
  Canvas.Font.Assign(Font);
  Canvas.Brush.Color := Color;
  if odSelected in State then
  begin
    Canvas.Brush.Color := FSelectionColor;
    Canvas.Font.Color := FSelectionText;
  end;
  Canvas.FillRect(Rect);
  if (Index >= 0) and (Index < Items.Count) then
  begin
    S := Items[Index];
    Inc(Rect.Left, MulDiv(3, CurrentPPI, 96));
    Winapi.Windows.DrawText(Canvas.Handle, PChar(S), Length(S), Rect,
      DT_SINGLELINE or DT_VCENTER or DT_END_ELLIPSIS or DT_NOPREFIX);
  end;
  if odFocused in State then Canvas.DrawFocusRect(Rect);
end;

procedure TFavoriteReorderList.PaintPreview;
var PS: TPaintStruct; DC: HDC; Buffer: Vcl.Graphics.TBitmap;
  R: TRect; H, I, Source, Y, W: Integer; S: string;
  procedure DrawRow(const ARect: TRect; AIndex: Integer; Selected: Boolean);
  var T: TRect;
  begin
    T := ARect;
    Buffer.Canvas.Brush.Color := Color;
    Buffer.Canvas.Font.Color := Font.Color;
    if Selected then
    begin
      Buffer.Canvas.Brush.Color := FSelectionColor;
      Buffer.Canvas.Font.Color := FSelectionText;
    end;
    Buffer.Canvas.FillRect(T);
    S := Items[AIndex];
    Inc(T.Left, MulDiv(3, CurrentPPI, 96));
    Winapi.Windows.DrawText(Buffer.Canvas.Handle, PChar(S), Length(S), T,
      DT_SINGLELINE or DT_VCENTER or DT_END_ELLIPSIS or DT_NOPREFIX);
  end;
begin
  DC := BeginPaint(Handle, PS);
  try
    W := ClientWidth;
    if (W <= 0) or (ClientHeight <= 0) then Exit;
    Buffer := Vcl.Graphics.TBitmap.Create;
    try
      Buffer.SetSize(W, ClientHeight);
      Buffer.Canvas.Font.Assign(Font);
      Buffer.Canvas.Brush.Color := Color;
      Buffer.Canvas.FillRect(Rect(0, 0, W, ClientHeight));
      H := Max(1, ItemHeight);
      for I := TopIndex to Min(Items.Count-1, TopIndex + ClientHeight div H) do
      begin
        if I = FCurrent then Continue;
        Source := I;
        if (FStart < FCurrent) and (I >= FStart) and (I < FCurrent) then Inc(Source)
        else if (FStart > FCurrent) and (I > FCurrent) and (I <= FStart) then Dec(Source);
        Y := (I-TopIndex)*H;
        R := Rect(0, Y, W, Y+H);
        DrawRow(R, Source, False);
      end;
      Y := EnsureRange(FMouseY-FOffset, 0, Max(0, ClientHeight-H));
      DrawRow(Rect(0, Y, W, Y+H), FStart, True);
      BitBlt(DC, 0, 0, W, ClientHeight, Buffer.Canvas.Handle, 0, 0, SRCCOPY);
    finally
      Buffer.Free;
    end;
  finally
    EndPaint(Handle, PS);
  end;
end;

procedure TFavoriteReorderList.WndProc(var Message: TMessage);
var P: TPoint; I: Integer; R: TRect;
begin
  case Message.Msg of
    WM_ERASEBKGND:
      if FDragging then begin Message.Result := 1; Exit; end;
    WM_PAINT:
      if FDragging then begin PaintPreview; Message.Result := 0; Exit; end;
    WM_LBUTTONDOWN:
      begin
        P := Point(SmallInt(LoWord(Message.LParam)), SmallInt(HiWord(Message.LParam)));
        I := ItemAtPos(P, True);
        if I >= 0 then
        begin
          SetFocus;
          ItemIndex := I;
          R := ItemRect(I);
          FStart := I; FCurrent := I; FDownY := P.Y;
          FOffset := P.Y - R.Top; FMouseY := P.Y;
          FPressed := True; FDragging := False;
          Winapi.Windows.SetCapture(Handle);
          Message.Result := 0; Exit;
        end;
      end;
    WM_MOUSEMOVE:
      if FPressed then
      begin
        MovePreview(SmallInt(HiWord(Message.LParam)));
        Message.Result := 0; Exit;
      end;
    WM_LBUTTONUP:
      if FPressed then
      begin
        FinishMove(True);
        Message.Result := 0; Exit;
      end;
    WM_KEYDOWN, CM_DIALOGKEY:
      if FPressed and (Message.WParam = VK_ESCAPE) then
      begin
        FinishMove(False);
        Message.Result := 1; Exit;
      end;
    WM_CANCELMODE, WM_CAPTURECHANGED, WM_KILLFOCUS:
      if FPressed then FinishMove(False);
  end;
  inherited WndProc(Message);
end;

procedure TFreePDFVCLRibbon.FavoriteListMoved(A, B: Integer);
begin
  if (A >= 0) and (B >= 0) and (A < FFavorites.Count) and
    (B < FFavorites.Count) and (A <> B) then FFavorites.Move(A, B);
end;

procedure TFreePDFVCLRibbon.ManageFavorites(Sender: TObject);
var
  F: TForm;
  OwnerForm: TCustomForm;
  C: TCheckBox;
  L: TLabel;
  B: TButton;
  Backup: TStringList;
  D, W, H, DesignIndex: Integer;
  SelectionColor, SelectionText: TColor;
  function S(Value: Integer): Integer;
  begin
    Result := MulDiv(Value, D, 96);
  end;
  function AddButton(const ACaption: string; X, Y, AWidth: Integer): TButton;
  begin
    Result := TPDFDesignButton.Create(F);
    Result.Parent := F;
    TPDFDesignButton(Result).SetDesign(DesignIndex);
    Result.SetBounds(X, Y, AWidth, S(30));
    Result.Anchors := [akLeft, akBottom];
    Result.Caption := ACaption;
  end;
begin
  OwnerForm := GetParentForm(Self);
  case FSelectedDesign of
    154: DesignIndex := 1;
    155: DesignIndex := 3;
    156: DesignIndex := 5;
    157: DesignIndex := 6;
  else DesignIndex := 0;
  end;
  SelectionColor := clHighlight;
  SelectionText := clHighlightText;
  if DesignIndex <> 0 then
  begin
    SelectionColor := FThemeAccent;
    if GetRValue(ColorToRGB(SelectionColor))*299 +
       GetGValue(ColorToRGB(SelectionColor))*587 +
       GetBValue(ColorToRGB(SelectionColor))*114 >= 128000 then
      SelectionText := clBlack
    else SelectionText := clWhite;
  end;
  D := CurrentPPI;
  if D <= 0 then D := 96;
  Backup := TStringList.Create;
  try
    Backup.Assign(FFavorites);
    F := TForm.CreateNew(OwnerForm);
    try
      F.Caption := FavText('Favoriten verwalten','Manage favorites');
      F.Position := poOwnerFormCenter;
      F.BorderStyle := bsDialog;
      F.Scaled := True;
      F.ScaleForPPI(D);
      F.Font.Name := 'Segoe UI';
      F.Font.Size := 9;
      F.ClientWidth := S(520);
      F.ClientHeight := S(360);
      W := F.ClientWidth;
      H := F.ClientHeight;
      L := TLabel.Create(F);
      L.Parent := F;
      L.Left := S(12); L.Top := S(12);
      L.Caption := FavText('Reihenfolge per Drag && Drop ändern.','Drag && drop to reorder.');
      FFavoriteList := TFavoriteReorderList.Create(F);
      FFavoriteList.Parent := F;
      FFavoriteList.SetBounds(S(12), S(36), W-S(24), H-S(154));
      FFavoriteList.Anchors := [akLeft, akTop, akRight, akBottom];
      FFavoriteList.IntegralHeight := False;
      TFavoriteReorderList(FFavoriteList).OnMoved := FavoriteListMoved;
      B := AddButton(FavText('Entfernen','Remove'), S(12), H-S(110), S(110));
      B.Tag := 1; B.OnClick := FavoriteListAction;
      B := AddButton(FavText('Gruppe ändern...','Change group...'), S(130), H-S(110), S(160));
      B.Tag := 2; B.OnClick := FavoriteListAction;
      C := TCheckBox.Create(F);
      C.Parent := F;
      C.SetBounds(S(12), H-S(72), W-S(24), S(26));
      C.Anchors := [akLeft, akRight, akBottom];
      C.Caption := FavText('Favoriten als Standard-Ribbon','Favorites as default ribbon');
      C.Checked := FFavoriteDefault;
      B := AddButton('OK', W-S(200), H-S(40), S(90));
      B.Anchors := [akRight, akBottom];
      B.ModalResult := mrOk; B.Default := True;
      B := AddButton(FavText('Abbrechen','Cancel'), W-S(102), H-S(40), S(90));
      B.Anchors := [akRight, akBottom];
      B.ModalResult := mrCancel; B.Cancel := True;
      ApplyPDFDialogDesign(F);
      TFavoriteReorderList(FFavoriteList).ApplySelectionPalette(SelectionColor, SelectionText);
      FavoriteListRefresh;
      if F.ShowModal=mrOk then
      begin
        FFavoriteDefault := C.Checked;
        SaveFavorites;
        PostMessage(Handle, WM_APP + 531, 0, 0);
      end
      else FFavorites.Assign(Backup);
    finally
      FFavoriteList := nil;
      F.Free;
    end;
  finally
    Backup.Free;
  end;
end;

procedure TFreePDFVCLRibbon.BuildRibbon;
begin
  AddTab('Start');
  AddGroup(0, 'Datei');
  AddCommand(0, 103, 'Öffnen', false);
  AddCommand(0, 104, 'Speichern', false);
  AddCommand(0, 105, 'Drucken', false);
  AddGroup(0, 'Arbeitsbereiche');
  AddCommand(0, 108, 'Arbeitsbereiche verwalten', false);
  AddCommand(0, 196, 'Arbeitsbereich speichern', false);
  AddCommand(0, 261, 'PDF-Zeitmaschine', false);
  AddGroup(0, 'Suche');
  AddCommand(0, 110, 'PDF durchsuchen', false);
  AddCommand(0, 111, 'Alle PDFs durchsuchen', false);
  AddTab('Ansicht');
  AddGroup(1, 'Anzeigen');
  AddCommand(1, 114, 'Miniaturen', false);
  AddCommand(1, 115, 'Seite anpassen', true);
  AddCommand(1, 116, 'Zoom +', false);
  AddCommand(1, 117, 'Zoom -', false);
  AddCommand(1, 214, '100%', false);
  AddCommand(1, 215, 'Doppelansicht', false);
  AddCommand(1, 216, 'Seitenweise', false);
  // Bisherige Registerkartenvorschau und zugehörige INI-Einstellung beibehalten.
  // Dies ist unabhängig von den Seitenminiaturen unter Ansicht.
  FTabPreviewCheck := TCheckBox.Create(Self);
  FTabPreviewCheck.Parent := TWinControl(TPanel(FPages[1]).Controls[
    TPanel(FPages[1]).ControlCount - 1]);
  FTabPreviewCheck.Tag := 197;
  FTabPreviewCheck.Caption := RibbonText('Registerkartenvorschau anzeigen');
  FTabPreviewCheck.Font.Name := 'Segoe UI';
  FTabPreviewCheck.Font.Size := 8;
  FTabPreviewCheck.SetBounds(380, RB_ROW_TOP, 180, RB_ROW_HEIGHT);
  FTabPreviewCheck.OnClick := TabPreviewCheckClick;
  if SameText(PDFLanguage, 'en') then
    FTabPreviewCheck.Hint := 'Show a preview when you move the pointer over a PDF tab.'
  else
    FTabPreviewCheck.Hint := 'Zeigt eine Vorschau, wenn Sie mit der Maus über eine PDF-Registerkarte fahren.';
  FTabPreviewCheck.ShowHint := True;
  TPanel(FTabPreviewCheck.Parent).Width := 566;
  AddGroup(1, 'Seiten');
  AddCommand(1, 210, 'Vorherige Seite', false);
  AddCommand(1, 211, 'Nächste Seite', false);
  AddCommand(1, 212, 'Seite – von –', false);
  AddGroup(1, 'Navigation');
  AddCommand(1, 217, 'Handwerkzeug', false);
  AddGroup(1, 'Bilder');
  // Three coherent columns, top-to-bottom: Zoom, rotation, output.
  // Keeping each related pair vertically adjacent avoids accidental clicks.
  AddCommand(1, 202, 'Bild vergrößern', false);
  AddCommand(1, 201, 'Bild verkleinern', false);
  AddCommand(1, 205, 'Ganzes Bild', false);
  AddCommand(1, 204, 'Bild rechts drehen', false);
  AddCommand(1, 203, 'Bild links drehen', false);
  AddCommand(1, 206, 'Bildbreite', false);
  AddCommand(1, 208, 'Bild speichern', false);
  AddCommand(1, 209, 'Bild drucken', false);
  AddCommand(1, 207, 'Originalgröße', false);
  AddCommand(1, 218, 'TIFF zurück', false);
  AddCommand(1, 219, 'TIFF weiter', false);
  AddGroup(1, 'Lesezeichen');
  AddCommand(1, 245, 'Lesezeichen', false);
  AddGroup(1, 'Vergleichen');
  AddCommand(1, 119, 'Ansicht teilen', false);
  AddCommand(1, 120, 'PDFs visuell vergleichen', false);
  AddTab('Bearbeiten');
  AddGroup(2, 'PDF-Objekte');
  AddCommand(2, 229, 'PDF-Objekte bearbeiten', false);
  AddGroup(2, 'Änderungen');
  AddCommand(2, 129, 'Rückgängig', false);
  AddCommand(2, 130, 'Wiederholen', false);
  AddGroup(2, 'Objekte');
  AddCommand(2, 123, 'Text einfügen', false);
  AddCommand(2, 133, 'Bild einfügen', false);
  AddGroup(2, 'Verknüpfungen');
  AddCommand(2, 135, 'Hyperlink hinzufügen', false);
  AddCommand(2, 177, 'Hyperlinks verwalten...', false);
  AddGroup(2, 'Anlagen');
  AddCommand(2, 142, 'PDF-Anlagen', false);
  AddGroup(2, 'Wasserzeichen');
  AddCommand(2, 137, 'Textwasserzeichen', false);
  AddCommand(2, 138, 'Bildwasserzeichen', false);
  AddGroup(2, 'Schrift');
  AddCommand(2, 174, 'Schriftart...', true);
  AddCommand(2, 175, 'Schriftgröße...', true);
  AddCommand(2, 176, 'Textfarbe...', false);
  AddCommand(2, 252, 'Fett', false);
  AddCommand(2, 253, 'Kursiv', false);
  AddCommand(2, 254, 'Unterstrichen', false);
  AddTab('Schwärzung');
  AddGroup(3, 'Schwärzung');
  AddCommand(3, 184, 'Schwärzen (optisch)', false);
  AddCommand(3, 146, 'Schwärzen', false);
  AddCommand(3, 194, 'Endgültig schwärzen...', false);
  AddTab('Messen');
  AddGroup(4, 'Messung');
  AddCommand(4, 145, 'Messen', false);
  AddCommand(4, 178, 'Maßstab...', false);
  AddCommand(4, 179, 'Messfarbe...', false);
  AddCommand(4, 180, 'Messbericht...', false);
  AddGroup(4, 'Einheiten');
  AddCommand(4, 181, 'mm', false);
  AddCommand(4, 182, 'cm', false);
  AddCommand(4, 183, 'Zoll', false);
  AddTab('Hilfe');
  AddGroup(5, 'Updates');
  AddCommand(5, 223, 'Nach Updates suchen...', false);
  // Vorhandene INI-Einstellung für die wöchentliche Aktualisierungsprüfung verwenden.
  FUpdateAutoCheck := TCheckBox.Create(Self);
  FUpdateAutoCheck.Parent := TWinControl(TPanel(FPages[5]).Controls[
    TPanel(FPages[5]).ControlCount - 1]);
  FUpdateAutoCheck.Tag := 222;
  FUpdateAutoCheck.Caption := RibbonText('Wöchentlich prüfen');
  FUpdateAutoCheck.Font.Name := 'Segoe UI';
  FUpdateAutoCheck.Font.Size := 8;
  FUpdateAutoCheck.SetBounds(9, RB_ROW_TOP + RB_ROW_STEP, 146, RB_ROW_HEIGHT);
  if SameText(PDFLanguage, 'en') then
    FUpdateAutoCheck.Hint := 'Automatically check for updates every week.'
  else
    FUpdateAutoCheck.Hint := 'Automatisch einmal pro Woche nach Updates suchen.';
  FUpdateAutoCheck.ShowHint := True;
  FUpdateAutoCheck.OnClick := UpdateAutoCheckClick;
  FReleaseNotesCheck := TCheckBox.Create(Self);
  FReleaseNotesCheck.Parent := FUpdateAutoCheck.Parent;
  FReleaseNotesCheck.Tag := 262;
  if SameText(PDFLanguage, 'en') then
    FReleaseNotesCheck.Caption := 'Show startup notice'
  else
    FReleaseNotesCheck.Caption := 'Starthinweis anzeigen';
  FReleaseNotesCheck.Font.Name := 'Segoe UI';
  FReleaseNotesCheck.Font.Size := 8;
  FReleaseNotesCheck.SetBounds(9, RB_ROW_TOP + 2 * RB_ROW_STEP, 166, RB_ROW_HEIGHT);
  FReleaseNotesCheck.Hint := DetailedRibbonHint(262);
  FReleaseNotesCheck.ShowHint := True;
  FReleaseNotesCheck.OnClick := ReleaseNotesCheckClick;
  TPanel(FUpdateAutoCheck.Parent).Width := 186;
  AddGroup(5, 'Information');
  AddCommand(5, 149, 'Funktionsübersicht', false);
  AddCommand(5, 150, 'Über FreePDF64', false);
  // Datei ist eine normale Registerkarte, kein separates Popup-Fenster.
  AddTab('Datei');
  AddGroup(6, 'Datei');
  AddCommand(6, 167, 'Home', false);
  AddCommand(6, 103, 'PDFs und Bilder öffnen...', false);
  AddCommand(6, 163, 'PDF neu laden (Änderungen verwerfen)', false);
  AddCommand(6, 220, 'PDF speichern unter...', false);
  AddGroup(6, 'Sicherheit');
  AddCommand(6, 259, 'Verschlüsselt speichern...', false);
  AddGroup(6, 'Export');
  AddCommand(6, -191, 'Seiten als Bilder exportieren...', false);
  AddCommand(6, -192, 'Seiten als Text exportieren...', false);
  AddCommand(6, 143, 'PDF-Bilder extrahieren...', false);
  AddCommand(6, 237, 'Per E-Mail senden...', false);
  AddGroup(6, 'Dokument');
  AddCommand(6, 141, 'Dokumenteigenschaften', false);
  AddCommand(6, 260, 'PDF-Dateigröße reduzieren...', false);
  AddGroup(6, 'Programm');
  AddCommand(6, 165, 'Beenden', false);
  AddTab('Anmerkungen');
  AddGroup(7, 'Kommentare');
  AddCommand(7, 124, 'Text hervorheben', false);
  AddCommand(7, 126, 'Kommentar hinzufügen', false);
  AddGroup(7, 'Zeichnen');
  AddCommand(7, 168, 'Freihand', false);
  AddCommand(7, 169, 'Linie', false);
  AddCommand(7, 170, 'Rechteck', false);
  AddCommand(7, 171, 'Ellipse', false);
  AddGroup(7, 'Zeichenoptionen');
  AddCommand(7, 172, 'Strichstärke...', true);
  AddCommand(7, 173, 'Farbe...', false);
  AddGroup(7, 'Verwaltung');
  AddCommand(7, 127, 'Kommentare verwalten', false);
  AddTab('Seite');
  AddGroup(8, 'Seitenverwaltung');
  AddCommand(8, 233, 'Seite löschen', false);
  AddCommand(8, 234, 'Seite 90° nach rechts', false);
  AddCommand(8, 235, 'Seite 90° nach links', false);
  AddCommand(8, 238, 'PDF davor einfügen...', false);
  AddCommand(8, 239, 'PDF danach einfügen...', false);
  AddCommand(8, 236, 'Seite extrahieren', false);
  AddGroup(8, 'Dokument');
  AddCommand(8, 224, 'PDFs zusammenführen...', false);
  AddTab('Ausfüllen');
  AddGroup(9, 'Formularnavigation');
  AddCommand(9, 230, 'Vorheriges Feld', false);
  AddCommand(9, 231, 'Nächstes Feld', false);
  AddGroup(9, 'Formularprüfung');
  AddCommand(9, 232, 'Pflichtfelder prüfen', false);
  AddGroup(9, 'Unterschriften');
  AddCommand(9, 134, 'Unterschrift hinzufügen', false);
  AddTab('Optionen');
  AddGroup(10, 'Standardansicht');
  AddCommand(10, 244, 'Standardlayout', True);
  AddCommand(10, 255, 'Standardseitenanzeige', True);
  AddCommand(10, 243, 'Standardvergrößerung', True);
  AddGroup(10, 'Sitzungswiederherstellung');
  AddCommand(10, 240, 'Erneute Nachfrage', false);
  AddCommand(10, 241, 'Automatisch wiederherstellen', false);
  AddCommand(10, 242, 'Startseite ohne Nachfrage', false);
  AddGroup(10, 'Allgemein');
  AddCommand(10, 225, 'Mit Windows starten', false);
  AddCommand(10, 226, 'Beim Start minimieren', false);
  AddCommand(10, 227, 'Beim Schließen in den Infobereich', false);
  AddCommand(10, 228, 'PDFs verknüpfen...', false);
  AddGroup(10, 'Design');
  AddCommand(10, 153, 'Design', false);
  AddGroup(10, 'Sprache / Language');
  AddCommand(10, 159, 'Deutsch', false);
  AddCommand(10, 160, 'English', false);


end;

end.

