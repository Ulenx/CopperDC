object DCView: TDCView
  Left = 120
  Top = 90
  Caption = 'Copper DC  |  In AD  0.5.0 beta'
  ClientHeight = 565
  ClientWidth = 840
  Position = poScreenCenter
  object MapImage: TImage
    Left = 10
    Top = 42
    Width = 820
    Height = 420
  end
  object InfoLabel: TLabel
    Left = 12
    Top = 12
    Width = 810
    Height = 22
    AutoSize = False
    Caption = 'Copper DC'
  end
  object StatusLabel: TLabel
    Left = 12
    Top = 470
    Width = 816
    Height = 45
    AutoSize = False
    WordWrap = True
    Caption = 'Single layer only'
  end
  object CancelBtn: TButton
    Left = 616
    Top = 522
    Width = 94
    Height = 30
    Caption = 'Cancel'
    ModalResult = 2
    Cancel = True
  end
  object CloseBtn: TButton
    Left = 720
    Top = 522
    Width = 100
    Height = 30
    Caption = 'Close'
    ModalResult = 1
    Cancel = True
  end
  object HintLabel: TLabel
    Left = 12
    Top = 530
    Width = 600
    Height = 23
    Caption = 'Blue = low, red = high.  White = source, gold = sink, grey = isolated.  No via transfer.'
  end
end