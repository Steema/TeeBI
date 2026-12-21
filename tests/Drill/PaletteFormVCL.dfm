object PaletteForm: TPaletteForm
  Caption = 'TeeBI  |  Colors i Altres  |  VCL'
  ClientWidth = 960
  ClientHeight = 600
  Constraints.MinWidth = 970
  Constraints.MinHeight = 440
  OnCreate = FormCreate
  object KindLabel: TLabel
    Left = 18
    Top = 12
    Width = 168
    Height = 21
    Caption = 'Gr'#224'fic'
  end
  object Kind: TComboBox
    Left = 18
    Top = 36
    Width = 170
    Height = 30
    Style = csDropDownList
    Items.Strings = (
      'Barres'
      'Horitzontals'
      'Sectors'
      'Punts'
      ''#192'rea')
    ItemIndex = 0
    OnChange = Changed
  end
  object AxisChoiceLabel: TLabel
    Left = 205
    Top = 12
    Width = 168
    Height = 21
    Caption = 'Dimensi'#243''
  end
  object AxisChoice: TComboBox
    Left = 205
    Top = 36
    Width = 170
    Height = 30
    Style = csDropDownList
    Items.Strings = (
      'Producte'
      'Data')
    ItemIndex = 0
    OnChange = Changed
  end
  object ModeLabel: TLabel
    Left = 392
    Top = 12
    Width = 168
    Height = 21
    Caption = 'Colors'
  end
  object Mode: TComboBox
    Left = 392
    Top = 36
    Width = 170
    Height = 30
    Style = csDropDownList
    Items.Strings = (
      'Autom'#224'tics'
      'Uniformes'
      'Expl'#237'cits')
    ItemIndex = 0
    OnChange = Changed
  end
  object MeasuresLabel: TLabel
    Left = 579
    Top = 12
    Width = 168
    Height = 21
    Caption = 'S'#232'ries'
  end
  object Measures: TComboBox
    Left = 579
    Top = 36
    Width = 170
    Height = 30
    Style = csDropDownList
    Items.Strings = (
      'Vendes'
      'Vendes i costos')
    ItemIndex = 0
    OnChange = Changed
  end
  object GroupingLabel: TLabel
    Left = 766
    Top = 12
    Width = 168
    Height = 21
    Caption = 'Altres'
  end
  object Grouping: TComboBox
    Left = 766
    Top = 36
    Width = 170
    Height = 30
    Style = csDropDownList
    Items.Strings = (
      'Agrupa'
      'Desagrupa')
    ItemIndex = 0
    OnChange = Changed
  end
  object Info: TLabel
    Left = 18
    Top = 78
    Width = 930
    Height = 26
    Caption = 'Vendes'
  end
  object Plot: TBIChart
    Left = 14
    Top = 112
    Width = 932
    Height = 470
    Anchors = [akLeft, akTop, akRight, akBottom]
    Options.Direction = Rows
    Options.Others = Yes
  end
end
