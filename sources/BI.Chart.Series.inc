// Input is a flat summary with one row per (axis, series) intersection.
// Preserve the original summary row even when TeeChart needs null placeholders.
procedure TBIChart.FillBySeries(const Axis,Split,Measure:TDataItem);
var Rows:array of array of TInteger;
    X,S:TNativeInteger;
    I,R:TInteger;
    Values:TList<TInteger>;
    Series:TChartSeries;
    LabelText:string;
begin
  Options.Items.Clear;
  Clear;
  if Axis.Count=0 then Exit;
  Axis.Stats;
  Split.Stats;
  if (Axis.DataMap=nil) or (Split.DataMap=nil) then Exit;

  SetLength(Rows,Split.DataMap.Count,Axis.DataMap.Count);
  for I:=0 to Axis.Count-1 do
    if not Axis.Missing[I] and not Split.Missing[I] and
       Axis.FindInMap(I,X) and Split.FindInMap(I,S) then
    begin
      if Rows[S,X]<>0 then raise EArgumentException.Create('Duplicate series intersection');
      Rows[S,X]:=I+1;
    end;

  for S:=0 to High(Rows) do
  begin
    Series:=Chart.NewSeries(Options.Series2D);
    Chart.SetAxesTitles(Series,Axis.Name,Measure.Name);
    Series.Title:=Split.DataMap.AsString(S);
    Values:=StartRows(Series);
    Series.BeginUpdate;
    try
      for X:=0 to High(Rows[S]) do
      begin
        R:=Rows[S,X]-1;
        if R<0 then LabelText:=Axis.DataMap.AsString(X)
        else LabelText:=Axis.DataToString(R);
        if (R<0) or Measure.Missing[R] then
        begin
          Series.AddNull(LabelText);
          R:=-1;
        end
        else Series.Add(Measure.NumberAt(R),LabelText);
        if Values<>nil then Values.Add(R);
      end;
    finally
      Series.EndUpdate;
    end;
  end;
  Options.Finish;
end;

{$IFDEF TEEPRO}
procedure TBIChart.FillGridXYZ(const X,Y,Z:TDataItem; const SeriesClass:TChartSeriesClass);
var Rows:TList<TInteger>;
    I:TInteger;
    Previous:TChartSeriesClass;
begin
  if (Z.Count<>X.Count) or not X.FormsGridWith(Y) then
    raise EArgumentException.Create('Expected a complete coordinate grid');
  Options.Items.Clear;
  Clear;
  Previous:=Chart.Series3D;
  try
    Chart.Series3D:=SeriesClass;
    TThreeDChart.CreateXYZ(Chart,X,Y,Z,nil,True);
  finally
    Chart.Series3D:=Previous;
  end;
  Rows:=StartRows(Chart[0]);
  if Rows<>nil then
    for I:=0 to X.Count-1 do Rows.Add(I);
end;
{$ENDIF}
