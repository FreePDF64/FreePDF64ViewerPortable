object PDFBrowserForm: TPDFBrowserForm
  Left = 303
  Top = 133
  Margins.Left = 8
  Margins.Top = 8
  Margins.Right = 8
  Margins.Bottom = 8
  Caption = 'FreePDF64-Viewer Portable'
  ClientHeight = 1415
  ClientWidth = 2228
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -30
  Font.Name = 'Segoe UI'
  Font.Style = []
  KeyPreview = True
  Position = poDesigned
  OnClose = FormClose
  OnCreate = FormCreate
  OnResize = FormResize
  OnShow = FormShow
  PixelsPerInch = 240
  TextHeight = 41
  object TimerPDF: TTimer
    Enabled = False
    Interval = 300
    OnTimer = TimerPDFTimer
    Left = 412
    Top = 160
  end
end
