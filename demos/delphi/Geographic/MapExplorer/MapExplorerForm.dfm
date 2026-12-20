object Explorer: TExplorer
  Left = 0
  Top = 0
  Caption = 'TeeChart  /  Mapes territorials'
  ClientHeight = 740
  ClientWidth = 1180
  Color = clWhite
  Constraints.MinHeight = 500
  Constraints.MinWidth = 976
  Font.Charset = DEFAULT_CHARSET
  Font.Color = 4336670
  Font.Height = -15
  Font.Name = 'Segoe UI'
  Position = poScreenCenter
  OnCreate = FormCreate
  OnDestroy = FormDestroy
  object Sidebar: TPanel
    Left = 0
    Top = 0
    Width = 328
    Height = 740
    Align = alLeft
    BevelOuter = bvNone
    Color = 16316148
    ParentBackground = False
    TabOrder = 0
    DesignSize = (
      328
      740)
    object Heading: TLabel
      Left = 20
      Top = 20
      Caption = 'Explorador de mapes'
      Font.Height = -23
      Font.Name = 'Segoe UI Semibold'
      ParentFont = False
    end
    object MapLabel: TLabel
      Left = 20
      Top = 59
      Caption = '&Mapa'
      FocusControl = MapFilter
    end
    object SearchLabel: TLabel
      Left = 20
      Top = 157
      Caption = '&Entitat'
      FocusControl = Search
    end
    object CountLabel: TLabel
      Left = 20
      Top = 222
      Caption = 'Entitats'
    end
    object MapFilter: TEdit
      Left = 20
      Top = 82
      Width = 288
      Height = 28
      TextHint = 'Filtra els mapes per nom o codi'
      TabOrder = 0
      OnChange = MapFilterChange
    end
    object Maps: TComboBox
      Left = 20
      Top = 116
      Width = 288
      Height = 28
      Style = csDropDownList
      DropDownCount = 32
      Sorted = True
      TabOrder = 1
      OnChange = MapsChange
    end
    object Search: TEdit
      Left = 20
      Top = 181
      Width = 288
      Height = 28
      TextHint = 'Cerca per nom o codi'
      TabOrder = 2
      OnChange = SearchChange
    end
    object Entities: TListBox
      Left = 20
      Top = 250
      Width = 288
      Height = 374
      Anchors = [akLeft, akTop, akRight, akBottom]
      ItemHeight = 20
      TabOrder = 3
      OnClick = EntitiesClick
      OnDblClick = EntitiesDblClick
    end
    object ZoomButton: TButton
      Left = 20
      Top = 637
      Width = 92
      Height = 36
      Anchors = [akLeft, akBottom]
      Caption = '&Amplia'
      TabOrder = 6
      OnClick = ZoomButtonClick
    end
    object CopyButton: TButton
      Left = 118
      Top = 637
      Width = 92
      Height = 36
      Anchors = [akLeft, akBottom]
      Caption = '&Copia'
      TabOrder = 7
      OnClick = CopyButtonClick
    end
    object ExportButton: TButton
      Left = 216
      Top = 637
      Width = 92
      Height = 36
      Anchors = [akLeft, akBottom]
      Caption = '&CSV...'
      TabOrder = 8
      OnClick = ExportButtonClick
    end
    object ClearButton: TButton
      Left = 20
      Top = 683
      Width = 137
      Height = 36
      Anchors = [akLeft, akBottom]
      Caption = '&Neteja'
      TabOrder = 4
      OnClick = ClearButtonClick
    end
    object ResetButton: TButton
      Left = 170
      Top = 683
      Width = 138
      Height = 36
      Anchors = [akLeft, akBottom]
      Caption = '&Restableix zoom'
      TabOrder = 5
      OnClick = ResetButtonClick
    end
  end
  object View: TPanel
    Left = 328
    Top = 0
    Width = 852
    Height = 740
    Align = alClient
    BevelOuter = bvNone
    TabOrder = 1
    object Toolbar: TPanel
      Left = 0
      Top = 0
      Width = 852
      Height = 50
      Align = alTop
      BevelOuter = bvNone
      Color = 16316148
      ParentBackground = False
      TabOrder = 1
      DesignSize = (
        852
        50)
      object Language: TComboBox
        Left = 720
        Top = 11
        Width = 118
        Height = 28
        Style = csDropDownList
        Anchors = [akTop, akRight]
        ItemIndex = 0
        TabOrder = 5
        Text = 'English'
        OnChange = LanguageChange
        Items.Strings = (
          'English'
          'Catal'#224)
      end
      object WorldButton: TButton
        Left = 14
        Top = 8
        Width = 124
        Height = 34
        Caption = 'Torna al &m'#243'n'
        TabOrder = 0
        OnClick = WorldButtonClick
      end
      object Borders: TCheckBox
        Left = 156
        Top = 12
        Width = 108
        Height = 26
        Caption = 'C&ontorns'
        Checked = True
        State = cbChecked
        TabOrder = 1
        OnClick = BordersClick
      end
      object BackButton: TButton
        Left = 272
        Top = 8
        Width = 152
        Height = 34
        Caption = 'Nivell &anterior'
        Visible = False
        TabOrder = 4
        OnClick = BackButtonClick
      end
      object SpainButton: TButton
        Left = 272
        Top = 8
        Width = 152
        Height = 34
        Caption = 'Torna a &Espanya'
        Visible = False
        TabOrder = 3
        OnClick = SpainButtonClick
      end
      object AvailableOnly: TCheckBox
        Left = 272
        Top = 12
        Width = 218
        Height = 26
        Caption = 'Nom'#233's pa'#239'sos amb mapa'
        TabOrder = 2
        OnClick = SearchChange
      end
    end
    object Pages: TPageControl
      Left = 0
      Top = 50
      Width = 852
      Height = 632
      ActivePage = MapTab
      Align = alClient
      TabOrder = 2
      OnChange = PagesChange
      object MapTab: TTabSheet
        Caption = 'Mapa'
      end
      object GeoTab: TTabSheet
        Caption = 'Geo'
        object GeoBar: TPanel
          Left = 0
          Top = 0
          Width = 844
          Height = 76
          Align = alTop
          BevelOuter = bvNone
          TabOrder = 0
          DesignSize = (
            844
            76)
          object GeoInfo: TLabel
            Left = 10
            Top = 46
            Width = 820
            Height = 22
            Anchors = [akLeft, akTop, akRight]
            AutoSize = False
            EllipsisPosition = epEndEllipsis
          end
          object GeoTables: TComboBox
            Left = 10
            Top = 9
            Width = 566
            Height = 28
            Style = csDropDownList
            Anchors = [akLeft, akTop, akRight]
            DropDownCount = 24
            TabOrder = 0
            OnChange = GeoTableChange
          end
          object GeoSearch: TEdit
            Left = 586
            Top = 9
            Width = 248
            Height = 28
            Anchors = [akTop, akRight]
            TabOrder = 1
            TextHint = 'Cerca a qualsevol columna'
            OnChange = GeoTableChange
          end
        end
        object GeoGrid: TDrawGrid
          Left = 0
          Top = 76
          Width = 844
          Height = 520
          Align = alClient
          DefaultColWidth = 160
          DefaultRowHeight = 28
          FixedCols = 0
          Options = [goFixedVertLine, goFixedHorzLine, goVertLine, goHorzLine, goColSizing, goRowSelect, goThumbTracking]
          TabOrder = 1
          OnClick = GeoClick
          OnDrawCell = GeoDrawCell
          OnSelectCell = GeoSelectCell
        end
      end
    end

    object Detail: TPanel
      Left = 0
      Top = 682
      Width = 852
      Height = 58
      Align = alBottom
      BevelOuter = bvNone
      Color = 4532000
      Font.Color = clWhite
      Font.Height = -16
      Font.Name = 'Segoe UI'
      ParentFont = False
      ParentBackground = False
      TabOrder = 0
    end
  end
end
