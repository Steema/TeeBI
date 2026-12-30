program StudioCheck;
{$APPTYPE CONSOLE}

uses System.SysUtils, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, Vcl.ComCtrls,
     VCLBI.Chart, VCLTee.Series, VCLTee.TeeDonut, VCLTee.TeeAnimations, StudioForm;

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
    Application.Initialize;
    Application.CreateForm(TStudio,Studio);
    Studio.Position:=poDesigned;
    Studio.Left:=-10000;
    Studio.Show;
    Application.ProcessMessages;
    CheckMotion;
    Studio.Hide;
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
