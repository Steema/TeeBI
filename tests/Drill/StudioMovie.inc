// Offline courtyard capture. Time is driven by the output frame number.
const
  Rate=60;
  Path:array[0..12,0..4] of Double=(
    // time, eye X/Z, look-at X/Y
    (0,0,-1170,0,-43),
    (3,-186,-822,-276,-65),
    (6,-444,-373,-507,-87),
    (7.5,-462,-354,-507,-87),
    (10,-170,-541,-152,-58),
    (12,92,-588,-25,-57),
    (14,141,-600,49,-59),
    (17,226,-510,374,-63),
    (19,294,-484,425,-65),
    (21,282,-559,343,-60),
    (23,158,-644,41,-52),
    (26,35,-782,4,-43),
    (30,0,-1170,0,-43));

type
  TMovieCanvas=class(VCLTee.TeCanvas.TCanvas3D);
  TMovie=class(TCapture)
    Detail:TBitmap;
    procedure BeforeDraw(Sender:TObject);
    procedure DetailStyle(const Style:string);
    procedure Pose(T:Double);
    procedure Render(Preview:Boolean);
  end;

procedure TMovie.Pose(T:Double);
var I:Integer;
    U,H:Double;

  function Slope(J,K:Integer):Double;
  var A,B:Double;
  begin
    if (J=0) or (J=High(Path)) then Exit(0);
    A:=(Path[J,K]-Path[J-1,K])/(Path[J,0]-Path[J-1,0]);
    B:=(Path[J+1,K]-Path[J,K])/(Path[J+1,0]-Path[J,0]);
    if A*B<=0 then Exit(0);
    Result:=2*A*B/(A+B);
  end;

  function At(K:Integer):Double;
  begin
    Result:=Path[I,K]+(Path[I+1,K]-Path[I,K])*U*U*(3-2*U)
           +H*U*(1-U)*((1-U)*Slope(I,K)-U*Slope(I+1,K));
  end;

begin
  I:=0;
  while T>Path[I+1,0] do Inc(I);
  H:=Path[I+1,0]-Path[I,0];
  U:=(T-Path[I,0])/H;
  with Court.GL.Camera do
  begin
    Position.Point.X:=At(1);
    Position.Point.Y:=-60;
    Position.Point.Z:=At(2);
    Target.Point.X:=At(3);
    Target.Point.Y:=At(4);
    Target.Point.Z:=0;
  end;
end;

procedure TMovie.BeforeDraw(Sender:TObject);
var X,Y:Integer;
begin
  Court.ChartBeforeDrawAxes(Sender);
  if Detail=nil then Exit;
  X:=Court.Chart1.Width div 2;
  Y:=Court.Chart1.Height div 2+115;
  TMovieCanvas(Court.Chart1.Canvas).BeginEntity('Panel');
  try
    Court.GL.Canvas.StretchDraw(Rect(X+200,Y-347,X+696,Y-44),Detail,998);
  finally
    TMovieCanvas(Court.Chart1.Canvas).EndEntity;
  end;
end;

procedure TMovie.DetailStyle(const Style:string);
var Plot:TBIChart;
begin
  FreeAndNil(Detail);
  Court.Chart1[2].Active:=Style='';
  if Style='' then Exit;
  Choose(Studio.Composer.DetailChartBox,'Detail: '+Style);
  Plot:=Chart(Studio.Composer.DetailPages);
  with Plot.Chart do
  begin
    Title.Visible:=False;
    Series[0].ValueColor[0]:=$00C78435;
    Series[0].ValueColor[1]:=$00399FEE;
    Series[0].ValueColor[2]:=$0095881F;
    Series[0].ValueColor[3]:=$00824FC1;
    Series[0].ValueColor[4]:=$00BD7B93;
    Series[0].ValueColor[5]:=$005C9846;
    Legend.Font.Height:=-26;
    Series[0].Marks.Font.Height:=-23;
    Detail:=TeeCreateBitmap(clWhite,Rect(0,0,992,606));
  end;
end;

procedure TMovie.Render(Preview:Boolean);
var N,Start,Guide,Previous:Integer;
    Tool:TTeeAnimationTool;
    Drill:TDrillAnimation;
    P:TPngImage;
    T:Double;
    FileName:string;

  procedure BeginDrill(GoingUp:Boolean);
  begin
    DetailStyle('');
    if GoingUp then Court.Navigate(Court.Up) else Court.Navigate(Court.Down);
    Tool:=Chart(Studio.Composer.SummaryPages).Chart.Animations[0] as TTeeAnimationTool;
    Drill:=Tool.Animations[0] as TDrillAnimation;
    Start:=N;
  end;

begin
  Image:=TBitmap.Create;
  Court:=TDrillCourt.Create(nil);
  Tool:=nil;
  try
    Studio.ClientWidth:=960;
    Studio.ClientHeight:=1490;
    Court.Position:=poDesigned;
    Court.Left:=-5000;
    Court.ClientWidth:=1920;
    Court.ClientHeight:=1080+Court.Tools.Height+Court.Status.Height+Court.HelpBar.Height;
    Court.Connect(Studio.Composer);
    Court.Clock.Enabled:=False;
    Court.Player.Pause;
    Court.Show;
    Application.ProcessMessages;
    Court.GL.Camera.FieldOfView:=43;
    Court.Chart1.OnBeforeDrawAxes:=BeforeDraw;
    Court.Chart1.OnAfterDraw:=Draw;
    Check((Court.Chart1.Width=1920) and (Court.Chart1.Height=1080),'Frame dimensions');
    Previous:=-1;
    Start:=-1000;
    for N:=0 to 30*Rate-1 do
    begin
      T:=N/Rate;
      case N of
        6*Rate:begin Court.Selection.ItemIndex:=3; Court.SelectItem(nil); end;
        12*Rate:begin
          BeginDrill(False);
          Choose(Court.Target,'Orders.Product');
        end;
        15*Rate:DetailStyle('Pie');
        18*Rate:begin Court.Selection.ItemIndex:=1; Court.SelectItem(nil); DetailStyle('Donut'); end;
        22*Rate:BeginDrill(True);
        26*Rate:begin Court.Selection.ItemIndex:=0; Court.SelectItem(nil); end;
      end;
      if N-Start=90 then
      begin
        Tool.Stop;
        CheckSynchronize;
        Court.Tick(nil);
      end;
      if Preview and (N mod 60<>0) and (N mod 60<>36) then Continue;
      if (N-Start<90) then
      begin
        Drill.NextFrame((N-Start)/90);
        Court.Tick(nil);
      end;
      Pose(T);
      Guide:=N*25 div Rate;
      if Guide<>Previous then
        Court.Player.Picture.LoadFromFile(Format('build\guide\%.4d.bmp',[Guide]));
      Previous:=Guide;
      Court.Chart1.Draw;
      if Preview then
      begin
        P:=TPngImage.Create;
        try
          P.Assign(Image);
          P.SaveToFile(Format('build\film\test%.4d.png',[N]));
        finally
          P.Free;
        end;
      end
      else
      begin
        FileName:=Format('build\film\%.4d.bmp',[N]);
        Image.SaveToFile(FileName);
      end;
      if N mod Rate=0 then
      begin
        Writeln('Frame ',N);
        Flush(Output);
      end;
    end;
  finally
    Court.Chart1.OnAfterDraw:=Court.ChartAfterDraw;
    Court.Chart1.OnBeforeDrawAxes:=Court.ChartBeforeDrawAxes;
    CheckSynchronize;
    Studio.Hide;
    Application.ProcessMessages;
    Court.Free;
    Image.Free;
    Detail.Free;
  end;
end;

