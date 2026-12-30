object DrillCourtForm: TDrillCourt
  Caption = 'TeeBI   /   Courtyard'
  ClientWidth = 1360
  ClientHeight = 820
  Constraints.MinWidth = 940
  Constraints.MinHeight = 580
  Position = poScreenCenter
  Font.Name = 'Segoe UI'
  Font.Height = -14
  KeyPreview = True
  OnKeyDown = KeyPressed
  OnKeyUp = KeyReleased
  OnDeactivate = StopWalking
  OnCreate = FormCreate
  OnDestroy = FormDestroy
  object Tools: TPanel
    Align = alTop
    Height = 62
    BevelOuter = bvNone
    ParentBackground = False
    Color = 4533530
    object Play: TButton
      Left = 16
      Top = 16
      Width = 92
      Height = 30
      Caption = 'Pause'
      OnClick = PlayClick
    end
    object OpenClip: TButton
      Left = 119
      Top = 16
      Width = 98
      Height = 30
      Caption = 'MP4...'
      OnClick = OpenClick
    end
    object Selection: TComboBox
      Left = 242
      Top = 16
      Width = 180
      Height = 30
      Style = csDropDownList
      OnChange = SelectItem
    end
    object Target: TComboBox
      Left = 434
      Top = 16
      Width = 154
      Height = 30
      Style = csDropDownList
      OnChange = ChangeTarget
    end
    object Down: TButton
      Left = 604
      Top = 16
      Width = 80
      Height = 30
      Caption = 'Down'
      OnClick = Navigate
    end
    object Up: TButton
      Left = 696
      Top = 16
      Width = 72
      Height = 30
      Caption = 'Up'
      OnClick = Navigate
    end
    object Back: TButton
      Left = 792
      Top = 16
      Width = 116
      Height = 30
      Caption = 'Back to studio'
      ModalResult = 1
      Cancel = True
    end
  end
  object Clock: TTimer
    Enabled = False
    Interval = 16
    OnTimer = Tick
    Left = 164
    Top = 104
  end
  object HelpBar: TPanel
    Align = alTop
    Top = 62
    Height = 30
    BevelOuter = bvNone
    Caption = 'W A S D   Walk      /      Right drag   Look      /      Home   Reset view      /      Click   Select      /      PgDn   Drill down      /      PgUp   Return'
  end
  object Status: TPanel
    Align = alBottom
    Height = 38
    BevelOuter = bvNone
  end
  object OpenDialog: TOpenDialog
    Filter = 'MP4 video (*.mp4)|*.mp4'
    Options = [ofFileMustExist, ofEnableSizing]
    Left = 108
    Top = 104
  end
  object Chart1: TChart
    Left = 0
    Top = 33
    Width = 1200
    Height = 800
    Align = alClient
    MarginLeft = 0
    MarginRight = 0
    MarginTop = 0
    MarginBottom = 0
    BevelOuter = bvNone
    Legend.Visible = False
    Title.Visible = False
    AxisVisible = False
    View3DWalls = False
    ClipPoints = False
    View3DOptions.Orthogonal = False
    View3DOptions.Perspective = 35
    View3DOptions.Rotation = 0
    View3DOptions.Elevation = 0
    Gradient.Visible = False
    BackImageMode = pbmStretch
    OnBeforeDrawAxes = ChartBeforeDrawAxes
    OnAfterDraw = ChartAfterDraw
    AllowPanning = pmNone
    Zoom.Allow = False
    OnMouseDown = PickColumn
    OnMouseMove = LookAround
    OnResize = FitCamera
    object Player: TVideoPlayerTool
      Loop = True
      Delay = 40
      OnFrame = VideoFrame
    end
  end
  object GL: TTeeOpenGL
    PixelLighting = True
    AmbientLight = 32
    Light.Directional = True
    Light.Position.X = -440
    Light.Position.Y = -780
    Light.Position.Z = 533
    Light.Color = $007F7F7F
    Light.Diffuse = $00EDF6FF
    Light.Specular = clWhite
    Light.Intensity = 98
    Light1.Directional = True
    Light1.Position.X = 400
    Light1.Position.Y = -250
    Light1.Position.Z = -600
    Light1.Color = $007F7F7F
    Light1.Specular = clWhite
    Light1.Diffuse = $00FFEDD7
    Light1.Intensity = 64
    Light1.Visible = True
    Camera.Active = True
    Camera.UseChartRotation = True
    Camera.Position.X = 165
    Camera.Position.Y = -34
    Camera.Position.Z = -830
    Camera.Target.X = 70
    Camera.Target.Y = -34
    Camera.Target.Z = 0
    Camera.FieldOfView = 43
    Shadow.AmbientOcclusion = 80
    Shadow.Mapping = True
    Shadow.MapSize = 2048
    Shadow.MapOpacity = 55
    Shadow.MapRadius = 2
    TeePanel = Chart1
    Active = True
    Left = 16
    Top = 50
  end
end
