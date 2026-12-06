unit uPDFErrorLogger;

interface

uses
  uPDFPortablePaths,
  System.SysUtils,
  System.Classes,
  System.SyncObjs;

type
  TPDFErrorLogger = class
  private
    FCriticalSection: TCriticalSection;
    FLogFileName: string;
    procedure AppendLog(const AText: string);
  public
    constructor Create;
    destructor Destroy; override;
    procedure LogException(const AContext: string; E: Exception);
    procedure HandleException(Sender: TObject; E: Exception);
    property LogFileName: string read FLogFileName;
  end;

implementation

uses
  Winapi.Windows,
  Vcl.Forms;

constructor TPDFErrorLogger.Create;
begin
  inherited Create;
  FCriticalSection := TCriticalSection.Create;
  FLogFileName := ViewerDataFolder + 'FreePDF_Error.log';
end;

destructor TPDFErrorLogger.Destroy;
begin
  FCriticalSection.Free;
  inherited Destroy;
end;

procedure TPDFErrorLogger.AppendLog(const AText: string);
var
  Stream: TFileStream;
  Bytes: TBytes;
begin
  // Logeinträge als UTF-8 ohne BOM anhängen.
  Bytes := TEncoding.UTF8.GetBytes(AText);
  if Length(Bytes) = 0 then
    Exit;

  FCriticalSection.Acquire;
  try
    try
      if FileExists(FLogFileName) then
        Stream := TFileStream.Create(FLogFileName,
          fmOpenReadWrite or fmShareDenyNone)
      else
        Stream := TFileStream.Create(FLogFileName,
          fmCreate or fmShareDenyNone);
      try
        Stream.Seek(0, soEnd);
        Stream.WriteBuffer(Bytes[0], Length(Bytes));
      finally
        Stream.Free;
      end;
    except
      // Fehler beim Protokollieren dürfen keinen weiteren
      // Fehler auslösen oder den Viewer beeinträchtigen.
    end;
  finally
    FCriticalSection.Release;
  end;
end;

procedure TPDFErrorLogger.LogException(const AContext: string;
  E: Exception);
var
  ContextText: string;
begin
  if E = nil then
    Exit;

  ContextText := Trim(AContext);
  if ContextText = '' then
    ContextText := 'Nicht naeher zugeordneter Programmfehler';

  AppendLog(
    '[' + FormatDateTime('yyyy-mm-dd hh:nn:ss.zzz', Now) + ']' + sLineBreak +
    'Thread-ID: ' + IntToStr(GetCurrentThreadId) + sLineBreak +
    'Kontext: ' + ContextText + sLineBreak +
    'Fehlertyp: ' + E.ClassName + sLineBreak +
    'Meldung: ' + E.Message + sLineBreak +
    StringOfChar('-', 72) + sLineBreak
  );
end;

procedure TPDFErrorLogger.HandleException(Sender: TObject; E: Exception);
var
  SenderText: string;
begin
  SenderText := '';
  if Sender <> nil then
    SenderText := Sender.ClassName;

  try
    LogException(SenderText, E);
  except
    // Keine Exceptions aus der Fehlerbehandlung weiterreichen.
  end;

  // VCL-Standarddialog anzeigen. Die Exception ist damit im zentralen
  // Application.OnException-Handler behandelt und wird nicht erneut
  // vom VCL-Standardhandler verarbeitet.
  try
    Application.ShowException(E);
  except
    // Fehler bei der Meldungsanzeige abfangen.
  end;
end;

end.
