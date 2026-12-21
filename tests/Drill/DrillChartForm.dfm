object DrillForm: TDrillForm
  Caption = 'TeeBI  |  Drill interactiu'
  ClientWidth = 1160
  ClientHeight = 580
  Constraints.MinWidth = 920
  Constraints.MinHeight = 400
  Position = poScreenCenter
  Font.Name = 'Segoe UI'
  Font.Height = -13
  KeyPreview = True
  OnCreate = FormCreate
  OnKeyDown = KeyPressed
  OnResize = FitPanels
  object Bar: TPanel
    Align = alTop
    Height = 60
    BevelOuter = bvNone
    object Home: TButton
      Left = 16
      Top = 14
      Width = 92
      Height = 32
      Caption = 'Inici'
      OnClick = Change
    end
    object Back: TButton
      Left = 116
      Top = 14
      Width = 92
      Height = 32
      Caption = 'Enrere'
      OnClick = Change
    end
    object Kind: TComboBox
      Left = 230
      Top = 16
      Width = 210
      Style = csDropDownList
      OnChange = Change
      Items.Strings = (
        'Barres verticals'
        'Barres horitzontals'
        'Sectors')
      ItemIndex = 0
    end
    object DetailLabel: TLabel
      Left = 470
      Top = 20
      Caption = 'Detall'
    end
    object Target: TComboBox
      Left = 536
      Top = 16
      Width = 190
      Style = csDropDownList
      OnChange = Change
    end
    object Example: TComboBox
      Left = 744
      Top = 16
      Width = 150
      Style = csDropDownList
      OnChange = SwitchData
      Items.Strings = (
        'Territoris'
        'Geo '#183' Catalunya'
        'Calendari')
      ItemIndex = 0
    end
  end
  object Status: TLabel
    Align = alBottom
    AutoSize = False
    Height = 48
    Layout = tlCenter
    Alignment = taCenter
  end
  object LeftPanel: TPanel
    Left = 0
    Top = 60
    Width = 580
    Height = 472
    Align = alLeft
    BevelOuter = bvNone
    Padding.Left = 6
    Padding.Right = 6
    object MainPages: TPageControl
      Align = alClient
      ActivePage = MainPlotTab
      object MainPlotTab: TTabSheet
        Caption = 'Gr'#224'fic'
        object Chart: TBIChart
          Align = alClient
          TrackRows = True
          Options.Others = No
          Options.Direction = Rows
          Chart.OnMouseDown = MousePressed
        end
      end
      object MainGridTab: TTabSheet
        Caption = 'Taula'
        object MainGrid: TBIGrid
          Align = alClient
          ReadOnly = True
          OnDblClick = GridDown
          OnDataChange = GridChanged
        end
      end
    end
  end
  object RightPanel: TPanel
    Left = 580
    Top = 60
    Width = 580
    Height = 472
    Align = alClient
    BevelOuter = bvNone
    Padding.Left = 6
    Padding.Right = 6
    object DetailPages: TPageControl
      Align = alClient
      ActivePage = DetailPlotTab
      object DetailPlotTab: TTabSheet
        Caption = 'Gr'#224'fic'
        object Detail: TBIChart
          Align = alClient
          TrackRows = True
          Options.Others = No
          Options.Direction = Rows
          Chart.OnMouseDown = DetailPressed
        end
      end
      object DetailGridTab: TTabSheet
        Caption = 'Taula'
        object DetailGrid: TBIGrid
          Align = alClient
          ReadOnly = True
        end
      end
    end
  end
end
