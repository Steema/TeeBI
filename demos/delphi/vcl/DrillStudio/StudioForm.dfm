object Studio: TStudio
  Caption = 'TeeBI Drill Studio  |  Coffee sales'
  ClientWidth = 1160
  ClientHeight = 760
  Constraints.MinWidth = 960
  Constraints.MinHeight = 640
  Position = poScreenCenter
  Font.Name = 'Segoe UI'
  Font.Height = -14
  OnCreate = FormCreate
  object Header: TPanel
    Align = alTop
    Height = 96
    Color = 4533530
    ParentBackground = False
    BevelOuter = bvNone
    object Brand: TLabel
      Left = 20
      Top = 13
      Caption = 'TeeBI   /   Drill Studio'
      Font.Name = 'Segoe UI'
      Font.Height = -23
      Font.Style = [fsBold]
      Font.Color = clWhite
    end
    object Scenario: TComboBox
      Left = 282
      Top = 16
      Width = 282
      Style = csDropDownList
      Items.Strings = (
        '01    Markets and cities'
        '02    Calendar and seasonality'
        '03    Product profit by channel'
        '04    Average order value')
      ItemIndex = 0
      OnChange = Start
    end
    object Restart: TButton
      Left = 580
      Top = 15
      Width = 120
      Height = 28
      Caption = 'Restart tour'
      OnClick = Start
    end
    object Courtyard: TButton
      Left = 716
      Top = 15
      Width = 152
      Height = 28
      Caption = '3D courtyard'
      OnClick = OpenCourt
    end
    object Guide: TLabel
      Left = 20
      Top = 56
      Width = 1110
      Height = 39
      Anchors = [akLeft, akTop, akRight]
      AutoSize = False
      WordWrap = True
      Font.Name = 'Segoe UI'
      Font.Height = -14
      Font.Color = 15071706
    end
  end
  object Footer: TPanel
    Align = alBottom
    Height = 38
    BevelOuter = bvNone
    Caption = '8,768 simulated orders   /   2024-2026   /   EUR        Select to preview below. Double-click to drill down. Up returns one level.'
  end
  object Composer: TBIComposer
    AlignWithMargins = True
    Margins.Left = 20
    Margins.Top = 16
    Margins.Right = 20
    Margins.Bottom = 6
    InitialDetailStyle = Donut
    Align = alClient
  end
end

