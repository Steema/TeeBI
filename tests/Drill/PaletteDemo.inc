type TDemoChart=class(TBIChart);

procedure TPaletteForm.FormCreate(Sender:TObject);
const
  Amount:array[0..13] of Integer=(320,245,170,135,90,16,15,14,13,12,11,10,9,8);
  Ink:array[0..3] of Integer=($996622,$408F18,$236CDA,$8044B2);
var I:Integer;
begin
  Data:=TDataItem.Create(True);
  Product:=Data.Items.Add('Producte',dkText);
  Dates:=Data.Items.Add('Data',dkDateTime);
  Sales:=Data.Items.Add('Vendes',dkDouble);
  Costs:=Data.Items.Add('Costos',dkDouble);
  Colors:=Data.Items.Add('Color',dkInt32);
  Data.Resize(Length(Amount));
  for I:=0 to High(Amount) do
  begin
    Product.TextData[I]:='Model '+Chr(65+I);
    Dates.DateTimeData[I]:=EncodeDate(2026,1,I+1);
    Sales.DoubleData[I]:=Amount[I];
    Costs.DoubleData[I]:=Round(Amount[I]*(0.4+0.12*(I mod 4)));
    Colors.Int32Data[I]:=Ink[I mod Length(Ink)];
  end;
  Changed(nil);
end;

destructor TPaletteForm.Destroy;
begin
  FreeAndNil(Plot);
  FreeAndNil(Data);
  inherited;
end;

procedure TPaletteForm.Changed(Sender:TObject);
begin
  if Data<>nil then
     ShowData(Kind.ItemIndex,AxisChoice.ItemIndex,Mode.ItemIndex,
              Measures.ItemIndex,Grouping.ItemIndex);
end;

procedure TPaletteForm.ShowData(K,A,M,N,G:Integer);
const
  Kinds:array[0..4] of TChartSeriesClass=
    (TBarSeries,THorizBarSeries,TPieSeries,TPointSeries,TAreaSeries);
var Axis:TDataItem;
    S:TChartSeries;
    I,H,J:Integer;
    V:Double;
    Msg:string;
begin
  Axis:=Product;
  if A=1 then Axis:=Dates;
  Plot.Options.Items.Colors:=nil;
  Plot.Options.Series2D:=Kinds[K];
  if G=0 then Plot.Options.Others:=TBIChartOthers.Yes
         else Plot.Options.Others:=TBIChartOthers.No;

  if N=1 then Plot.Fill([Axis,Sales,Costs])
         else Plot.Fill([Axis,Sales]);

  if M=2 then
  begin
    Plot.Options.Items.Colors:=Colors;
    TDemoChart(Plot).DirectRefresh;
    Msg:='Colors del camp Color';
  end
  else if M=1 then
  begin
    for I:=0 to Plot.Chart.SeriesCount-1 do
       Plot.Chart[I].ColorEachPoint:=False;
    Msg:='Uniforme per sèrie';
  end
  else if Plot.Chart[0].ColorEachPoint then Msg:='Automàtic · color per punt'
  else Msg:='Automàtic · color per sèrie';

  // Fill supplies (date, amount). Horizontal bars require (amount, date).
  if (K=1) and (A=1) then
    for J:=0 to Plot.Chart.SeriesCount-1 do
    begin
      S:=Plot.Chart[J];
      S.BeginUpdate;
      try
        for I:=0 to S.Count-1 do
        begin
          V:=S.XValue[I];
          S.XValue[I]:=S.YValue[I];
          S.YValue[I]:=V;
        end;
        S.XValues.DateTime:=False;
        S.YValues.DateTime:=True;
      finally
        S.EndUpdate;
      end;
    end;

  H:=Length(Plot.OtherRows);
  if H>0 then
  begin
    S:=Plot.Chart[0];
    if S.YMandatory then I:=S.Count-1 else I:=0;
    S.Labels[I]:=Format('Altres (%d)',[H]);
    Msg:=Msg+Format('     |     Altres en gris · %d productes · %.0f vendes',[H,S.MandatoryValueList[I]]);
  end
  else if G=1 then Msg:=Msg+'     |     Sense agrupar'
  else Msg:=Msg+'     |     Altres requereix productes, una sèrie i barres o sectors';
  Info.{$IFDEF PALETTEFMX}Text{$ELSE}Caption{$ENDIF}:=Msg;
end;

procedure TPaletteForm.Verify;
var K,A,M,N,G,I,J:Integer;
    Total:Double;
    S:TChartSeries;
begin
  if (Kind.Items.Count<>5) or (Length(Plot.OtherRows)<>9) then
     raise Exception.Create('Inici');
  for K:=0 to 4 do
    for A:=0 to 1 do
      for M:=0 to 2 do
        for N:=0 to 1 do
          for G:=0 to 1 do
          begin
            ShowData(K,A,M,N,G);
            S:=Plot.Chart[0];
            Total:=0;
            for J:=0 to S.Count-1 do
              Total:=Total+S.MandatoryValueList[J];
            if Abs(Total-1068)>0.001 then
               raise Exception.CreateFmt('Total %f, tipus %d',[Total,K]);
            if Length(Plot.OtherRows)>0 then
            begin
              if S.YMandatory then I:=S.Count-1 else I:=0;
              if (S.MandatoryValueList[I]<>108) or
                 ((Cardinal(S.ValueColor[I]) and $FFFFFF)<>$909090) then
                 raise Exception.CreateFmt('Altres %d %d',[K,M]);
            end;
            if (Plot.Chart.SeriesCount<>N+1) or
               (Length(Plot.OtherRows)<>9*Ord((K<3) and (A+N+G=0))) then
              raise Exception.CreateFmt('Opcions %d %d %d %d %d',[K,A,M,N,G]);
          end;
end;


