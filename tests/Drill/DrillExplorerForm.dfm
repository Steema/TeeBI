inherited Explorer: TExplorer
  Caption = 'TeeBI | Explorador Drill'
  inherited Bar: TPanel
    Height = 112
    inherited Example: TComboBox
      Visible = False
    end
    object SourcesLabel: TLabel
      Left = 16
      Top = 50
      Caption = 'Dades'
    end
    object Sources: TComboBox
      Left = 16
      Top = 73
      Width = 195
      Style = csDropDownList
      OnChange = LoadSource
    end
    object TablesLabel: TLabel
      Left = 230
      Top = 50
      Caption = 'Taula'
    end
    object Tables: TComboBox
      Left = 230
      Top = 73
      Width = 185
      Style = csDropDownList
      OnChange = AnalyzeTable
    end
    object DimsLabel: TLabel
      Left = 430
      Top = 50
      Caption = 'Dimensions'
    end
    object Dims: TComboBox
      Left = 430
      Top = 73
      Width = 220
      Style = csDropDownList
      OnChange = Explore
    end
    object MeasuresLabel: TLabel
      Left = 665
      Top = 50
      Caption = 'Mesures i agregats'
    end
    object Measures: TComboBox
      Left = 665
      Top = 73
      Width = 230
      Style = csDropDownList
      OnChange = Explore
    end
  end
end
