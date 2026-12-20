program DrillChartTest;
{$IFDEF TESTFMX}{$APPTYPE CONSOLE}{$ELSE}{$APPTYPE GUI}{$ENDIF}
uses System.SysUtils, System.Classes, DrillGeo, BI.Arrays, BI.DataItem, BI.DataSource,
{$IFDEF TESTFMX}
  FMXBI.Visualizer, FMX.Forms, FMXTee.Engine, FMXTee.Series, FMXBI.Chart.Plugin, FMXBI.Chart;
{$ELSE}
  VCLBI.Visualizer, Winapi.Windows, DrillChartForm, Vcl.Forms, VCLTee.TeEngine, VCLTee.Series, VCLBI.Chart.Plugin, VCLBI.Chart;
{$ENDIF}

type TTestChart=class(TBIChart);

procedure Log(const Text:string);
{$IFDEF TESTFMX}
begin
  Writeln(Text);
{$ELSE}
var S:UTF8String;
    N:DWORD;
begin
  S:=UTF8String(Text+#13#10);
  WriteFile(GetStdHandle(STD_OUTPUT_HANDLE),S[1],Length(S),N,nil);
{$ENDIF}
end;

procedure Check(OK:Boolean; const Msg:String);
begin
  if not OK then raise Exception.Create(Msg);
end;

procedure CheckComposer;
var Sales,Counties,Towns:TDataItem;
    Items:TStringList;
begin
  Sales:=GeoSales(Counties,Towns);
  Items:=TStringList.Create;
  try
    TBIVisualizerUI.AddGroupByItems(Items,Sales['Municipi'],0);
    Check((Items.Count=3) and (Items.Objects[1]=Towns['Name']) and
          (Items.Objects[2]=Counties['Name']),'Composer Geo');
    Log('OK  BIComposer: '+Items[1]+' / '+Items[2]);
  finally
    Items.Free;
    Sales.Free;
  end;
end;

procedure Test;
var D,L,V,G:TDataItem;
    C:TTestChart;
    Cursor:TDataCursor;
    I,J:Integer;
    R:TInteger;
begin
  D:=TDataItem.Create(True);
  C:=TTestChart.Create(nil);
  Cursor:=TDataCursor.Create(nil);
  try
    L:=D.Items.Add('Product',dkText);
    V:=D.Items.Add('Sales',dkDouble);
    G:=D.Items.Add('Group',dkText);
    D.Resize(13);
    for I:=0 to 12 do
    begin
      L.TextData[I]:='P'+IntToStr(I);
      V.DoubleData[I]:=100+I;
      G.TextData[I]:=IntToStr(I mod 2);
    end;
    C.Options.Series2D:=THorizBarSeries;
    C.Options.Others:=TBIChartOthers.No;
    C.Options.Direction:=TBIChartDirection.Rows;
    Cursor.Data:=D;
    Cursor.Index:=[2,9,5,0];
    C.Fill(Cursor,[L,V]);
    Check(not C.PointToRow(C.Chart[0],0,R),'disabled');
    C.TrackRows:=True;
    C.Fill(Cursor,[L,V]);
    Check(C.PointToRow(C.Chart[0],0,R) and (R=0),'reverse');
    Check(C.PointToRow(C.Chart[0],3,R) and (R=2),'reverse end');
    Check(not C.PointToRow(C.Chart[0],4,R),'invalid index');
    C.Options.Items.Group:=G;
    C.DirectRefresh;
    Check(C.Chart.SeriesCount=2,'groups');
    for I:=0 to 1 do
      for J:=0 to 1 do
      begin
        Check(C.PointToRow(C.Chart[I],J,R),'group row');
        Check(C.Chart[I].MandatoryValueList[J]=100+R,'group value');
      end;
    Log('OK  Cursor, barres horitzontals i grups');
    C.Options.Items.Group:=nil;
    C.Options.Direction:=TBIChartDirection.Columns;
    C.Fill(Cursor,[L,V]);
    Check(C.Chart.SeriesCount=4,'column count');
    for I:=0 to 3 do
       Check(C.PointToRow(C.Chart[I],0,R) and (R=Cursor.Index[I]),'column row');
    Log('OK  Series per columnes');
    Cursor.Index:=nil;
    C.Options.Direction:=TBIChartDirection.Rows;
    C.Options.Others:=TBIChartOthers.Yes;
    for I:=0 to 11 do V.DoubleData[I]:=1;
    V.DoubleData[12]:=900;
    C.Fill(Cursor,[L,V]);
    Check(Length(C.OtherRows)=12,'others count');
    Check(not C.PointToRow(C.Chart[0],0,R),'others is not a single row');
    Check(C.PointToRow(C.Chart[0],1,R) and (R=12),'visible row');
    Log('OK  Altres i fila visible');
    C.TrackRows:=False;
    Check(not C.PointToRow(C.Chart[0],0,R),'disable');
  finally
    C.Free;
    Cursor.Free;
    D.Free;
  end;
end;

{$IFNDEF TESTFMX}
var Main:TDrillForm;
{$ENDIF}
begin
  try
    Application.Initialize;
    {$IFNDEF TESTFMX}
    if not SameText(ParamStr(1),'--batch') then
    begin
      Application.CreateForm(TDrillForm,Main);
      Application.Run;
      Exit;
    end;
    {$ENDIF}
    Test;
    CheckComposer;
    {$IFNDEF TESTFMX}
    Main:=TDrillForm.Create(nil);
    try
      Main.Verify;
      Log('OK  VCL: tres tipus de grafic, descens, enrere i inici');
      Log('OK  TBIGrid: pestanyes, ordre, seleccio i canvi de detall');
      Log('OK  Geo: comarques, municipis i retorn a la mostra');
    finally
      Main.Free;
    end;
    {$ENDIF}
  except
    on E:Exception do
    begin
      if SameText(ParamStr(1),'--batch') then Log('ERROR  '+E.Message)
      else Application.ShowException(E);
      ExitCode:=1;
    end;
  end;
end.
