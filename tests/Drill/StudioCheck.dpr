program StudioCheck;
{$APPTYPE CONSOLE}

uses System.SysUtils, System.Classes, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, Vcl.ComCtrls,
     VCLBI.Chart, VCLTee.TeCanvas, VCLTee.TeEngine, VCLTee.Series, VCLTee.TeeDonut, VCLTee.TeeAnimations, StudioForm, DrillCourt, Winapi.Windows, Vcl.Graphics, Vcl.Imaging.pngimage;

procedure Check(OK:Boolean; const Msg:string);
begin
  if not OK then raise Exception.Create(Msg);
end;

function Chart(Pages:TPageControl):TBIChart;
begin
  Result:=Pages.Pages[0].Controls[0] as TBIChart;
end;

procedure Choose(Box:TComboBox; const Name:string);
begin
  Box.ItemIndex:=Box.Items.IndexOf(Name);
  Check(Box.ItemIndex>=0,Name+' missing in '+Box.Items.CommaText);
  Box.OnChange(Box);
end;

type
  TCapture=class
    Court:TDrillCourt;
    Image:TBitmap;
    procedure Draw(Sender:TObject);
    procedure Fail(Sender:TObject; E:Exception);
  end;

procedure TCapture.Fail(Sender:TObject; E:Exception);
begin
  Writeln(E.ClassName,' ',E.Message);
  Flush(Output);
  Halt(1);
end;

procedure TCapture.Draw(Sender:TObject);
begin
  Court.ChartAfterDraw(Sender);
  Court.GL.Canvas.BufferToBitmap(Image,Court.Chart1.ClientRect);
end;

procedure SaveStudio(const Name:string);
var Picture:TPngImage;
    Bitmap:TBitmap;
begin
  Bitmap:=Studio.GetFormImage;
  try
    Picture:=TPngImage.Create;
    try
      Picture.Assign(Bitmap);
      Picture.SaveToFile('build\'+Name+'.png');
    finally
      Picture.Free;
    end;
  finally
    Bitmap.Free;
  end;
end;

procedure GuideFrames;

  procedure SavePlot(PlotPages:TPageControl; const Name:string);
  var Bitmap:TBitmap;
      Picture:TPngImage;
      I:Integer;
  begin
    with Chart(PlotPages).Chart do
    begin
      Title.Visible:=False;
      BottomAxis.Title.Visible:=False;
      LeftAxis.Title.Visible:=False;
      BottomAxis.LabelsFont.Height:=-33;
      LeftAxis.LabelsFont.Height:=-31;
      LeftAxis.Grid.Visible:=False;
      BottomAxis.Grid.Visible:=False;
      if PlotPages=Studio.Composer.SummaryPages then
      begin
        LeftAxis.Visible:=False;
        for I:=0 to Series[0].Count-1 do
          if I=Studio.Composer.SummaryRow then Series[0].ValueColor[I]:=$003F98EE
          else Series[0].ValueColor[I]:=$00C79256;
      end
      else
      begin
        BottomAxis.Visible:=False;
        for I:=0 to Series[0].Count-1 do Series[0].ValueColor[I]:=$00969713;
      end;
      Series[0].Marks.Font.Height:=-33;
      Bitmap:=TeeCreateBitmap(clWhite,Rect(0,0,880,556));
    end;
    Picture:=TPngImage.Create;
    try
      Picture.Assign(Bitmap);
      Picture.SaveToFile('build\'+Name+'.png');
    finally
      Picture.Free;
      Bitmap.Free;
    end;
  end;

  procedure Pair(const Name:string);
  begin
    SavePlot(Studio.Composer.SummaryPages,Name+'Left');
    SavePlot(Studio.Composer.DetailPages,Name+'Right');
  end;

begin
  with Studio.Composer do
  begin
    AnimateDrill:=False;
    Choose(DetailChartBox,'Detail: Horizontal bar');
    Pair('France');
    SelectSummaryRow(3);
    Pair('Spain');
    Check(DrillDown,'Guide down');
    Choose(TargetBox,'Orders.Product');
    Pair('Barcelona');
    SelectSummaryRow(1);
    Pair('Madrid');
    Check(DrillUp,'Guide up');
    Pair('Return');
    AnimateDrill:=True;
  end;
end;

{$I StudioMovie.inc}

procedure CheckCourt;
var C:TCapture;
    Start:UInt64;
    I,Before,Duration:Integer;
    Key:Word;
    Motion:TTeeAnimationTool;

  procedure SaveCourt(const Shot:string);
  var P:TPngImage;
  begin
    with C.Court do
    begin
      Chart1.OnAfterDraw:=C.Draw;
      Chart1.Draw;
      Chart1.OnAfterDraw:=ChartAfterDraw;
      P:=TPngImage.Create;
      try
        P.Assign(C.Image);
        P.SaveToFile('build\'+Shot+'.png');
      finally
        P.Free;
      end;
    end;
  end;

begin
  C:=TCapture.Create;
  try
    Application.OnException:=C.Fail;
    C.Image:=TBitmap.Create;
    C.Court:=TDrillCourt.Create(nil);
    with C.Court do
    begin
      Position:=poDesigned;
      Left:=-4000;
      Connect(Studio.Composer);
      Show;
      Start:=GetTickCount64;
      repeat
        CheckSynchronize;
        Application.ProcessMessages;
        Sleep(15);
      until ((Player.Position>=12) and (GetTickCount64-Start>600)) or (GetTickCount64-Start>8000);
      Writeln('Frames ',Player.Position,' ',Status.Caption);
      SaveCourt('Court');
      Check(Player.Position>=12,'No video frames');
      PlayClick(nil);
      Check(Player.Paused,'Pause');
      PickColumn(nil,mbLeft,[],Round(Chart1.Width*0.53),Chart1.Height div 2);
      Check(Studio.Composer.SummaryRow=3,'Selection');
      PlayClick(nil);
      Check(not Player.Paused,'Resume');
      Before:=Player.Position;
      Duration:=TTeeAnimationTool(Chart(Studio.Composer.SummaryPages).Chart.Animations[0]).Animations[0].Duration;
      Key:=Ord('W');
      KeyPressed(nil,Key,[]);
      Navigate(Down);
      Motion:=Chart(Studio.Composer.SummaryPages).Chart.Animations[0] as TTeeAnimationTool;
      Check(Motion.Running,'Court drill down animation');
      Start:=GetTickCount64;
      repeat
        Sleep(12);
        CheckSynchronize;
        Application.ProcessMessages;
      until (GetTickCount64-Start>160);
      CheckSynchronize;
      Tick(nil);
      SaveCourt('Moving');
      Key:=Ord('W');
      KeyReleased(nil,Key,[]);
      Check(GL.Camera.Position.Z>-830,'Walking');
      Check(Player.Position>Before,'Video while walking');
      Check(Studio.Composer.DrillLevel=1,'Court down');
      Navigate(Up);
      Check(Motion.Running,'Court drill up animation');
      LookAround(nil,[ssRight],Round(Chart1.Width*0.53)-90,Chart1.Height div 2);
      Check(GL.Camera.Target.X<0,'Look left');
      Start:=GetTickCount64;
      repeat
        Sleep(12);
        CheckSynchronize;
        Application.ProcessMessages;
      until (not Motion.Running) or (GetTickCount64-Start>3000);
      Check(not Motion.Running,'Animation did not finish');
      Tick(nil);
      SaveCourt('Look');
      Key:=VK_HOME;
      KeyPressed(nil,Key,[]);
      Check(GL.Camera.Position.Z=-830,'Reset camera');
      Check(Motion.Animations[0].Duration=Duration,'Restore drill timing');
      Check(Studio.Composer.DrillLevel=0,'Court up');
      Check(Studio.Composer.SummaryRow=3,'Court history');
      for I:=1 to 3 do
      begin
        Studio.Scenario.ItemIndex:=I;
        Studio.Start(nil);
        Selection.ItemIndex:=0;
        SelectItem(nil);
        Chart1.Draw;
      end;
    end;
  finally
    C.Court.Free;
    C.Image.Free;
    Application.OnException:=nil;
    C.Free;
  end;
end;

procedure CheckMotion;
var Motion:TTeeAnimationTool;
    Main:TBIChart;
begin
  Main:=Chart(Studio.Composer.SummaryPages);
  Main.Chart.Repaint;
  Check(Studio.Composer.DrillDown,'Animated down');
  Check(Main.Chart.Animations.Count>0,'Missing drill animation');
  Motion:=Main.Chart.Animations[0] as TTeeAnimationTool;
  Check(Motion.Animations[0] is TDrillAnimation,'Wrong animation');
  Check(Motion.Running,'Drill down did not start');
  Motion.Stop;
  Main.Chart.Repaint;
  Check(Studio.Composer.DrillUp,'Animated up');
  Check(Motion.Running,'Drill up did not start');
  Motion.Stop;
end;

procedure Verify;
var I:Integer;
begin
  with Studio.Composer do
  for I:=0 to Studio.Scenario.Items.Count-1 do
  begin
    Studio.Scenario.ItemIndex:=I;
    Studio.Start(nil);
    Check(PreviewData<>nil,Studio.Scenario.Text);
    case I of
      0: begin
           Check(PreviewData.Count=2,'Cities');
           Check(Chart(DetailPages).Chart[0] is TDonutSeries,'Initial donut');
           Choose(ChartBox,'Summary: Pie');
           Check(Chart(SummaryPages).Chart[0] is TPieSeries,'Pie');
           Choose(DetailChartBox,'Detail: Line');
           Check(Chart(DetailPages).Chart[0] is TLineSeries,'Line');
           Check(Chart(SummaryPages).Chart[0] is TPieSeries,'Independent summary');
           Choose(ChartBox,'Summary: Horizontal bar');
           Check(Chart(SummaryPages).Chart[0] is THorizBarSeries,'Horizontal');
           Choose(ChartBox,'Summary: Points');
           Check(Chart(SummaryPages).Chart[0] is TPointSeries,'Points');
         end;
      1: Check(Data.Count=3,'Years');
      2: Check((SeriesBox.Text='Channel') and (ChartBox.Items.IndexOf('Summary: Pie')<0),'Multi-series');
      3: Check(AggregateBox.Text='Average','Average');
    end;
    Check(DrillDown and (DrillLevel=1),'Down');
    Check(DrillUp and (DrillLevel=0),'Up');
    if I=0 then Check((ChartBox.Text='Summary: Points') and
                      (DetailChartBox.Text='Detail: Line'),'Style history');
    DrillReset;
  end;
end;

begin
  try
    Check(FindResource(HInstance,'COURTSKY',RT_RCDATA)<>0,'Missing sky');
    Check(FindResource(HInstance,'COURTGUIDE',RT_RCDATA)<>0,'Missing guide');
    Application.Initialize;
    Application.CreateForm(TStudio,Studio);
    Studio.Position:=poDesigned;
    Studio.Left:=-10000;
    Studio.Show;
    Application.ProcessMessages;
    if (ParamStr(1)='--preview') or (ParamStr(1)='--film') then
    begin
      with TMovie.Create do
      try
        Application.OnException:=Fail;
        Render(ParamStr(1)='--preview');
      finally
        Application.OnException:=nil;
        Free;
      end;
      Verify;
      Studio.Free;
      Writeln('Movie checks passed');
      Exit;
    end;
    CheckMotion;
    Studio.Hide;
    if SameText(ParamStr(1),'--guide') then GuideFrames;
    if SameText(ParamStr(1),'--court') then
    begin
      Studio.Composer.AnimateDrill:=False;
      Studio.Show;
      SaveStudio('Markets');
      Studio.Composer.SelectSummaryRow(3);
      SaveStudio('Spain');
      Studio.Composer.DrillDown;
      SaveStudio('Cities');
      Studio.Composer.DrillUp;
      Studio.Composer.SelectSummaryRow(0);
      Studio.Composer.AnimateDrill:=True;
      CheckCourt;
      Studio.Hide;
    end;
    Verify;
    Writeln('Studio checks passed');
  except
    on E:Exception do
    begin
      Writeln(E.Message);
      ExitCode:=1;
    end;
  end;
end.
