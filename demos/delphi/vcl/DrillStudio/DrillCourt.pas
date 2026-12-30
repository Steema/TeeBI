unit DrillCourt;

interface

uses System.Classes, System.Types, Vcl.Forms, Vcl.Graphics, Vcl.Controls,
  Vcl.Dialogs, Vcl.StdCtrls, Vcl.ExtCtrls, VCLTee.Chart, VCLTee.Series,
  VCLTee.TeEngine, VCLTee.TeeOpenGL, VCLTee.TeeVideoPlayer, VCLBI.Visualizer;

type
  TDrillCourt=class(TForm)
    Chart1:TChart;
    GL:TTeeOpenGL;
    Player:TVideoPlayerTool;
    Tools,Status,HelpBar:TPanel;
    Clock:TTimer;
    OpenDialog:TOpenDialog;
    Play,OpenClip,Down,Up,Back:TButton;
    Selection,Target:TComboBox;
    procedure Tick(Sender:TObject);
    procedure KeyPressed(Sender:TObject; var Key:Word; Shift:TShiftState);
    procedure KeyReleased(Sender:TObject; var Key:Word; Shift:TShiftState);
    procedure StopWalking(Sender:TObject);
    procedure LookAround(Sender:TObject; Shift:TShiftState; X,Y:Integer);
    procedure FormCreate(Sender:TObject);
    procedure FormDestroy(Sender:TObject);
    procedure ChartBeforeDrawAxes(Sender:TObject);
    procedure ChartAfterDraw(Sender:TObject);
    procedure FitCamera(Sender:TObject);
    procedure VideoFrame(Sender:TObject);
    procedure PlayClick(Sender:TObject);
    procedure OpenClick(Sender:TObject);
    procedure SelectItem(Sender:TObject);
    procedure ChangeTarget(Sender:TObject);
    procedure Navigate(Sender:TObject);
    procedure PickColumn(Sender:TObject; Button:TMouseButton; Shift:TShiftState; X,Y:Integer);
  private
    Composer:TBIComposer;
    Frame:TPicture;
    Clip:string;
    Held:set of Byte;
    LastTick:UInt64;
    Mouse:TPoint;
    Yaw,Pitch:Double;
    Transition:TBitmap;
    OriginalDuration:Integer;
    Columns,Rows:TBarSeries;
    First:Integer;
    FColumnCategories,FRowCategories:TChartAxis;
    function AddDisplayAxis(Horizontal:Boolean; const Min,Max:Double):TChartAxis;
    procedure RefreshTransition;
    procedure RestoreDuration;
    procedure Aim;
    procedure UpdateScene;
    procedure StartVideo(const Path:string);
  public
    procedure Connect(Source:TBIComposer);
    class procedure Explore(Source:TBIComposer);
  end;

implementation

uses Winapi.Windows, System.Math, System.SysUtils, System.IOUtils, Vcl.Imaging.jpeg,
  VCLTee.TeCanvas, VCLTee.TeeProcs, VCLTee.TeeAnimations, VCLBI.Chart, BI.DataItem;

{$R *.dfm}
{$R CourtMedia.res}

const
  CourtDepth=1800;
  LeftEdge=-234;
  RightEdge=288;
  Span=396;
  MaxBars=6;

type
  TScreenCanvas=class(TCanvas3D);

  TBlock = record
    X, Z, Width, Depth, Height, Base: Integer;
  end;

  TCourtSeries = class(TBarSeries)
  private
    Blocks: array of TBlock;
  public
    procedure AddBlock(X,Z,W,D,H,Base:Integer; AColor:TColor);
    function CalcBarBounds(ValueIndex: Integer): TRect; override;
  end;

function CourtCenterX(Chart: TCustomAxisPanel): Integer;
begin
  Result := (Chart.ChartRect.Left + Chart.ChartRect.Right) div 2;
end;

function CourtFloorY(Chart: TCustomAxisPanel): Integer;
begin
  Result := (Chart.ChartRect.Top + Chart.ChartRect.Bottom) div 2 + 115;
end;

procedure TCourtSeries.AddBlock(X,Z,W,D,H,Base:Integer; AColor:TColor);
var I: Integer;
begin
  I := Count;
  if I >= Length(Blocks) then SetLength(Blocks, 2*I+16);
  Blocks[I].X := X;
  Blocks[I].Z := Z;
  Blocks[I].Width := W;
  Blocks[I].Depth := D;
  Blocks[I].Height := H;
  Blocks[I].Base := Base;
  AddXY(I, H, '', AColor);
end;

function TCourtSeries.CalcBarBounds(ValueIndex: Integer): TRect;
var B: TBlock;
begin
  B := Blocks[ValueIndex];
  StartZ := ParentChart.Width3D div 2 + B.Z - B.Depth div 2;
  EndZ := StartZ + B.Depth;
  MiddleZ := (StartZ + EndZ) div 2;
  Result.Left := CourtCenterX(ParentChart) + B.X - B.Width div 2;
  Result.Right := Result.Left + B.Width;
  Result.Bottom := CourtFloorY(ParentChart) - B.Base;
  Result.Top := Result.Bottom - B.Height;
end;

function TDrillCourt.AddDisplayAxis(Horizontal: Boolean; const Min, Max: Double): TChartAxis;
const
  Ink = $002C2119;
begin
  Result := Chart1.CustomAxes.Add;
  Result.Horizontal := Horizontal;
  Result.Visible := False;
  Result.SetMinMax(Min, Max);
  Result.Increment := 1;
  Result.LabelStyle := talValue;
  Result.AxisValuesFormat := '0';
  Result.MinorTicks.Visible := False;
  Result.Axis.Color := Ink;
  Result.Ticks.Color := Ink;
  Result.LabelsFont.Color := Ink;
  Result.LabelsFont.Name := 'Segoe UI';
  Result.LabelsFont.Height := -13;
  Result.Title.Font.Assign(Result.LabelsFont);
  Result.Title.Font.Height := -18;
end;


procedure TDrillCourt.FormCreate(Sender:TObject);

  function Layer(Bevel:Boolean):TCourtSeries;
  begin
    Result:=TCourtSeries.Create(Self);
    Result.ParentChart:=Chart1;
    Result.MultiBar:=mbNone;
    Result.BarPen.Visible:=False;
    Result.Marks.Visible:=False;
    Result.Dark3D:=False;
    Result.ColorEachPoint:=True;
    if Bevel then
    begin
      Result.BarStyle:=bsBevel;
      Result.BevelSize:=11;
      Result.BarBrush.Material.Enabled:=True;
      Result.BarBrush.Material.Metallic:=0.65;
      Result.BarBrush.Material.Roughness:=0.31;
    end;
  end;

var X,Y,Z:Integer;
    B:TCourtSeries;
    Sky:TJPEGImage;
    Stream:TResourceStream;
begin
  Frame:=TPicture.Create;
  Player.Picture:=Frame;
  Chart1.CustomWidth3D:=True;
  Chart1.Width3D:=CourtDepth;
  Sky:=TJPEGImage.Create;
  try
    Stream:=TResourceStream.Create(HInstance,'COURTSKY',RT_RCDATA);
    try
      Sky.LoadFromStream(Stream);
      Chart1.BackImage.Assign(Sky);
    finally
      Stream.Free;
    end;
  finally
    Sky.Free;
  end;
  GL.Environment:=TEnvironment.Studio;
  GL.Environment.Background.Visible:=False;
  GL.Environment.Intensity:=74;
  GL.Environment.Rotation:=145;
  Yaw:=ArcTan(-95/830);
  FitCamera(nil);

  B:=Layer(False);
  B.AddBlock(0,-540,3000,2100,6,-14,$00463C39);
  for X:=-14 to 14 do
  begin
    for Z:=-10 to 3 do
      B.AddBlock(X*144,Z*144,143,143,8,-8,$00BBBABA);
    for Y:=0 to 2 do
      B.AddBlock(X*144,290,143,20,85,Y*86,$008A8480);
  end;
  for Z:=-10 to 2 do
    for Y:=0 to 2 do
    begin
      B.AddBlock(1250,Z*144,20,143,85,Y*86,$00908C89);
      B.AddBlock(-1250,Z*144,20,143,85,Y*86,$00908C89);
    end;
  B.AddBlock(-507,94,176,120,14,0,$00413324);
  B.AddBlock(-507,98,36,32,144,12,$00413324);
  B.AddBlock(-507,72,418,24,243,80,$00332619);
  B.AddBlock(-36,-10,420,82,62,0,$00B7A58F);
  B.AddBlock(448,120,514,36,356,0,$00B7A58F);
  for X:=0 to Chart1.Axes.Count-1 do Chart1.Axes[X].Visible:=False;
  Chart1.AxisBehind:=False;
  Chart1.AxisVisible:=True;
  FColumnCategories:=AddDisplayAxis(True,-0.5,0.5);
  FColumnCategories.ZPosition:=47;
  FRowCategories:=AddDisplayAxis(False,-0.5,0.5);
  FRowCategories.ZPosition:=53;
  Columns:=Layer(True);
  Rows:=Layer(True);
end;

procedure TDrillCourt.FitCamera(Sender:TObject);
begin
  if (GL<>nil) and (Chart1.Width>0) and (Chart1.Height>0) then
    GL.Camera.FieldOfView:=RadToDeg(2*ArcTan(Max(295.0,757.0*Chart1.Height/Chart1.Width)/830));
end;

procedure TDrillCourt.ChartBeforeDrawAxes(Sender:TObject);
var X,Y:Integer;

  procedure Screen(const R:TRect; Image:TGraphic; Z:Integer);
  begin
    // Panel textures are frame-local. A normal brush caches the first bitmap.
    TScreenCanvas(Chart1.Canvas).BeginEntity('Panel');
    try
      GL.Canvas.StretchDraw(R,Image,CourtDepth div 2+Z);
    finally
      TScreenCanvas(Chart1.Canvas).EndEntity;
    end;
  end;

begin
  if (Rows=nil) or (FRowCategories=nil) or (Frame=nil) then Exit;
  X:=CourtCenterX(Chart1);
  Y:=CourtFloorY(Chart1);
  if Assigned(Transition) then
    Screen(Rect(X-246,Y-313,X+174,Y-62),Transition,-45)
  else if Columns.Count>0 then
    FColumnCategories.CustomDrawStartEnd(Y-52,Y-30,Y-62,False,X+LeftEdge,X+LeftEdge+Span);
  if Rows.Active and (Rows.Count>0) then
    FRowCategories.CustomDrawStartEnd(X+RightEdge-8,X+RightEdge-36,X+RightEdge,False,Y-327,Y-43);
  if Assigned(Frame.Graphic) and not Frame.Graphic.Empty then
    Screen(Rect(X-707,Y-314,X-307,Y-89),Frame.Graphic,58);
end;

procedure TDrillCourt.ChartAfterDraw(Sender:TObject);
var I:Integer;
    X,Y:Integer;
    B:TBlock;
    Heading:string;
begin
  if Rows=nil then Exit;
  X:=CourtCenterX(Chart1);
  Y:=CourtFloorY(Chart1);
  with Chart1.Canvas do
  begin
    Font.Name:='Segoe UI';
    Font.Height:=-13;
    Font.Color:=$00261C11;
    Brush.Style:=bsClear;
    if Transition=nil then
      for I:=0 to Columns.Count-1 do
      begin
        B:=TCourtSeries(Columns).Blocks[I];
        TextOut3D(X+B.X-TextWidth(Columns.Labels[I]) div 2,Y-B.Base-B.Height-20,850,Columns.Labels[I]);
      end;
    if Rows.Count=0 then Heading:='End of path'
    else Heading:=Selection.Text+'  /  '+Target.Text;
    Font.Height:=-17;
    TextOut3D(X+448-TextWidth(Heading) div 2,Y-33,952,Heading);
    Font.Height:=-13;
    if Rows.Active then
    for I:=0 to Rows.Count-1 do
    begin
      B:=TCourtSeries(Rows).Blocks[I];
      TextOut3D(X+RightEdge+B.Width+6,Y-B.Base-B.Height div 2-7,953,Rows.Labels[I]);
    end;
  end;
end;

function Category(Data:TDataItem; I:Integer):string;
begin
  Result:=Data.Items[0].DataToString(I);
  if Data.Items.Count=3 then Result:=Result+' / '+Data.Items[1].DataToString(I);
end;

procedure TDrillCourt.UpdateScene;
const Palette:array[0..5] of TColor=($00CE7839,$00A28925,$00408F40,$00754CBF,$00B56578,$00BD62A2);
  procedure Fill(Data:TDataItem; Bars:TCourtSeries; Axis:TChartAxis; Vertical:Boolean);
  var I,J,N,Offset,Step,Size:Integer;
      Largest,V:Double;
      Field:TDataItem;
      Color:TColor;
      Name:string;
  begin
    Bars.Clear;
    Axis.Items.Clear;
    if (Data=nil) or (Data.Count=0) then Exit;
    Field:=Data.Items[Data.Items.Count-1];
    if Vertical then Offset:=First else Offset:=0;
    N:=Min(MaxBars,Integer(Data.Count)-Offset);
    Axis.SetMinMax(-0.5,N-0.5);
    Largest:=0;
    for I:=0 to N-1 do Largest:=Max(Largest,Field.NumberAt(I+Offset));
    if Largest<=0 then Largest:=1;
    for I:=0 to N-1 do
    begin
      J:=I+Offset;
      V:=Field.NumberAt(J);
      Name:=Category(Data,J);
      Color:=Palette[J mod Length(Palette)];
      if Vertical then
      begin
        Step:=Span div N;
        Size:=Max(1,Round(250*V/Largest));
        if J=Composer.SummaryRow then Color:=$003F98EE;
        Bars.AddBlock(LeftEdge+I*Step+Step div 2,-10,Min(78,Step*7 div 10),68,Size,62,Color);
      end
      else
      begin
        Step:=284 div N;
        Size:=Max(1,Round(322*V/Largest));
        Bars.AddBlock(RightEdge+Size div 2,79,Size,42,Min(58,Step*2 div 3),
          43+I*Step+(Step-Min(58,Step*2 div 3)) div 2,Color);
      end;
      Bars.Labels[I]:=FormatFloat('#,##0.##',V);
      if Length(Name)>11 then Name:=Copy(Name,1,10)+'...';
      Axis.Items.Add(I,Name);
    end;
  end;
var I:Integer;
begin
  Chart1.AutoRepaint:=False;
  try
    Selection.Items.BeginUpdate;
    try
      Selection.Clear;
      for I:=0 to Composer.Data.Count-1 do Selection.Items.Add(Category(Composer.Data,I));
      Selection.ItemIndex:=Composer.SummaryRow;
    finally
      Selection.Items.EndUpdate;
    end;
    Target.Items.Assign(Composer.TargetBox.Items);
    Target.ItemIndex:=Composer.TargetBox.ItemIndex;
    First:=Max(0,Selection.ItemIndex div MaxBars*MaxBars);
    Fill(Composer.Data,TCourtSeries(Columns),FColumnCategories,True);
    Fill(Composer.PreviewData,TCourtSeries(Rows),FRowCategories,False);
    FColumnCategories.Title.Caption:=Composer.Data.Items[Composer.Data.Items.Count-1].Name;
    Down.Enabled:=Rows.Count>0;
    Up.Enabled:=Composer.DrillLevel>0;
    Status.Caption:=Format('%s    |    %d-%d of %d     /     %s    >    %s',
      [FColumnCategories.Title.Caption,First+1,First+Columns.Count,Composer.Data.Count,Selection.Text,Target.Text]);
    if not Down.Enabled then Status.Caption:=Status.Caption+'   End of path'
    else if Composer.PreviewData.Count>MaxBars then
      Status.Caption:=Status.Caption+Format('   (first %d of %d)',[MaxBars,Composer.PreviewData.Count]);
  finally
    Chart1.AutoRepaint:=True;
    Chart1.Invalidate;
  end;
end;

procedure TDrillCourt.SelectItem(Sender:TObject);
begin
  Composer.SelectSummaryRow(Selection.ItemIndex);
  UpdateScene;
end;

procedure TDrillCourt.ChangeTarget(Sender:TObject);
begin
  Composer.TargetBox.ItemIndex:=Target.ItemIndex;
  Composer.TargetBox.OnChange(Composer.TargetBox);
  UpdateScene;
end;

procedure TDrillCourt.RestoreDuration;
var Main:TBIChart;
begin
  if OriginalDuration=0 then Exit;
  Main:=Composer.SummaryPages.Pages[0].Controls[0] as TBIChart;
  TDrillAnimation(TTeeAnimationTool(Main.Chart.Animations[0]).Animations[0]).Duration:=OriginalDuration;
  OriginalDuration:=0;
end;

procedure TDrillCourt.Navigate(Sender:TObject);
begin
  RestoreDuration;
  if Sender=Up then Composer.DrillUp else Composer.DrillDown;
  UpdateScene;
  RefreshTransition;
end;

procedure TDrillCourt.RefreshTransition;
var Main:TBIChart;
    Tool:TTeeAnimationTool;
    Next:Vcl.Graphics.TBitmap;
begin
  // Use the composer's own live TDrillAnimation, including its split-bar effect.
  Main:=Composer.SummaryPages.Pages[0].Controls[0] as TBIChart;
  if (Main.Chart.Animations.Count>0) and
     (Main.Chart.Animations[0] is TTeeAnimationTool) then
  begin
    Tool:=TTeeAnimationTool(Main.Chart.Animations[0]);
    if Tool.Running and (Tool.Animations.Count>0) and (Tool.Animations[0] is TDrillAnimation) then
    begin
      // Allow enough rendered frames for a shadow-mapped scene.
      if OriginalDuration=0 then
      begin
        OriginalDuration:=Tool.Animations[0].Duration;
        Tool.Animations[0].Duration:=Max(OriginalDuration,1250);
      end;
      Next:=Main.Chart.TeeCreateBitmap;
      Transition.Free;
      Transition:=Next;
      Columns.Active:=False;
      Chart1.Invalidate;
      Exit;
    end;
  end;
  if Transition<>nil then
  begin
    RestoreDuration;
    FreeAndNil(Transition);
    Columns.Active:=True;
    Chart1.Invalidate;
  end;
end;

procedure TDrillCourt.Aim;
begin
  with GL.Camera do
  begin
    Target.Point.X:=Position.X+1030*Sin(Yaw)*Cos(Pitch);
    Target.Point.Y:=Position.Y+1030*Sin(Pitch);
    Target.Point.Z:=Position.Z+1030*Cos(Yaw)*Cos(Pitch);
  end;
  Chart1.Invalidate;
end;

procedure TDrillCourt.Tick(Sender:TObject);
var NowTick:UInt64;
    Step,Fwd,Side:Double;
begin
  NowTick:=GetTickCount64;
  Step:=Min(0.1,(NowTick-LastTick)/1000)*320;
  LastTick:=NowTick;
  Fwd:=Ord(87 in Held)-Ord(83 in Held);
  Side:=Ord(68 in Held)-Ord(65 in Held);
  if (Fwd<>0) or (Side<>0) then
  begin
    Step:=Step/Hypot(Fwd,Side);
    with GL.Camera.Position do
    begin
      Point.X:=EnsureRange(X+Step*(Side*Cos(Yaw)+Fwd*Sin(Yaw)),-890.0,890.0);
      Point.Z:=EnsureRange(Z+Step*(Fwd*Cos(Yaw)-Side*Sin(Yaw)),-1200.0,-145.0);
    end;
    Aim;
  end;
  if Transition<>nil then RefreshTransition;
end;

procedure TDrillCourt.KeyPressed(Sender:TObject; var Key:Word; Shift:TShiftState);
begin
  if Selection.DroppedDown or Target.DroppedDown or (Shift*[ssAlt,ssCtrl]<>[]) then Exit;
  case Key of
    65,68,83,87: Include(Held,Key);
    VK_HOME:
      begin
        GL.Camera.Position.Point.X:=165;
        GL.Camera.Position.Point.Z:=-830;
        Yaw:=ArcTan(-95/830);
        Pitch:=0;
        Aim;
      end;
    VK_NEXT,VK_PRIOR:
      if not (Key in Held) then
      begin
        Include(Held,Key);
        if (Key=VK_NEXT) and Down.Enabled then Navigate(Down)
        else if (Key=VK_PRIOR) and Up.Enabled then Navigate(Up);
      end;
  else Exit;
  end;
  Key:=0;
end;

procedure TDrillCourt.KeyReleased(Sender:TObject; var Key:Word; Shift:TShiftState);
begin
  if Key<=255 then Exclude(Held,Key);
end;

procedure TDrillCourt.StopWalking(Sender:TObject);
begin
  Held:=[];
end;

procedure TDrillCourt.LookAround(Sender:TObject; Shift:TShiftState; X,Y:Integer);
begin
  if ssRight in Shift then
  begin
    Yaw:=EnsureRange(Yaw+(X-Mouse.X)*0.004,-1.45,1.45);
    Pitch:=EnsureRange(Pitch+(Y-Mouse.Y)*0.004,-0.75,0.75);
    Mouse:=Point(X,Y);
    Aim;
  end;
end;

procedure TDrillCourt.PickColumn(Sender:TObject; Button:TMouseButton; Shift:TShiftState; X,Y:Integer);
var U,V,DX,DY,DZ,T,Focal:Double;
    I:Integer;
    B:TBlock;
begin
  Mouse:=Point(X,Y);
  if (Button<>mbLeft) or Assigned(Transition) then Exit;
  // Ray through the pixel in camera coordinates, intersecting each bar's front.
  Focal:=Chart1.Height/(2*Tan(DegToRad(GL.Camera.FieldOfView/2)));
  U:=(X-Chart1.Width/2)/Focal;
  V:=(Y-Chart1.Height/2)/Focal;
  DX:=U*Cos(Yaw)+Sin(Yaw)*(Cos(Pitch)-V*Sin(Pitch));
  DY:=Sin(Pitch)+V*Cos(Pitch);
  DZ:=-U*Sin(Yaw)+Cos(Yaw)*(Cos(Pitch)-V*Sin(Pitch));
  if DZ<=0 then Exit;
  for I:=0 to Columns.Count-1 do
  begin
    B:=TCourtSeries(Columns).Blocks[I];
    T:=(B.Z-B.Depth div 2-GL.Camera.Position.Z)/DZ;
    X:=Round(GL.Camera.Position.X+T*DX);
    Y:=115-Round(GL.Camera.Position.Y+T*DY);
    if (Abs(X-B.X)<=B.Width div 2) and InRange(Y,B.Base,B.Base+B.Height) then
    begin
      Selection.ItemIndex:=First+I;
      SelectItem(nil);
      if (ssDouble in Shift) and Down.Enabled then Navigate(Down);
      Exit;
    end;
  end;
end;

procedure TDrillCourt.VideoFrame(Sender:TObject);
begin
  Chart1.Invalidate;
end;

procedure TDrillCourt.StartVideo(const Path:string);
begin
  Player.Stop;
  Player.FileName:=Path;
  try
    Player.Play;
    Play.Caption:='Pause';
  except
    on E:Exception do
    begin
      Play.Caption:='Play';
      Status.Caption:=E.Message;
    end;
  end;
end;

procedure TDrillCourt.PlayClick(Sender:TObject);
begin
  if Player.Playing and not Player.Paused then
  begin
    Player.Pause;
    Play.Caption:='Play';
  end
  else
  begin
    if Player.Paused then Player.Play else StartVideo(Player.FileName);
    if Player.Playing then Play.Caption:='Pause';
  end;
end;

procedure TDrillCourt.OpenClick(Sender:TObject);
begin
  if OpenDialog.Execute then StartVideo(OpenDialog.FileName);
end;

procedure TDrillCourt.Connect(Source:TBIComposer);
var S:TResourceStream;
begin
  Composer:=Source;
  UpdateScene;
  Clip:=TPath.Combine(TPath.GetTempPath,TPath.GetRandomFileName+'.mp4');
  S:=TResourceStream.Create(HInstance,'COURTGUIDE',RT_RCDATA);
  try
    S.SaveToFile(Clip);
  finally
    S.Free;
  end;
  StartVideo(Clip);
  LastTick:=GetTickCount64;
  Clock.Enabled:=True;
end;

procedure TDrillCourt.FormDestroy(Sender:TObject);
begin
  Clock.Enabled:=False;
  RestoreDuration;
  FreeAndNil(Transition);
  Player.Stop;
  Player.Picture:=nil;
  FreeAndNil(Frame);
  if Clip<>'' then System.SysUtils.DeleteFile(Clip);
end;

class procedure TDrillCourt.Explore(Source:TBIComposer);
var View:TDrillCourt;
begin
  View:=TDrillCourt.Create(nil);
  try
    View.Connect(Source);
    View.ShowModal;
  finally
    View.Free;
  end;
end;

end.
