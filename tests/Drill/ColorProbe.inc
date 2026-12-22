type
  TCase = (baseline, repeatDraw, off, onEach, explicitColor, multiple, multiEach,
           paletteMode, themed, converted, rangeMode, plainEach, themeOff, themeOn, fromOff, depthView);
const
  Cases:array[TCase] of string=('base','repeat','off','on','explicit','multi','multiOn',
                              'palette','theme','convert','range','plain','themeOff','themeOn','fromOff','depth');

procedure Snapshot(Plot:TChart; const FileName:string);
var B:TBitmap;
    {$IFNDEF TESTFMX}PNG:TPngImage;{$ENDIF}
begin
  B:=Plot.TeeCreateBitmap({$IFDEF TESTFMX}TAlphaColors.White{$ELSE}clWhite{$ENDIF},Plot.GetRectangle);
  try
    {$IFDEF TESTFMX}
    B.SaveToFile(FileName);
    {$ELSE}
    PNG:=TPngImage.Create;
    try
      PNG.Assign(B);
      PNG.SaveToFile(FileName);
    finally
      PNG.Free;
    end;
    {$ENDIF}
  finally
    B.Free;
  end;
end;

procedure Run(Kind:TChartSeriesClass; Mode:TCase);
var Host:TColorHost;
    S,Other:TChartSeries;
    Initial,BeforeDraw:Boolean;
    I:Integer;
    Colors,Flags:string;

  function Sample(AClass:TChartSeriesClass):TChartSeries;
  begin
    Result:=AClass.Create(Host);
    Result.ParentChart:=Host.Plot;
    Initial:=Result.ColorEachPoint;
    if Result is TGISRaster then
    begin
      TGISRaster(Result).Path:=ExpandFileName('dcu\Color\tiles');
      TGISRaster(Result).SetBounds(-75,75,-179,179);
      Exit;
    end;
    Result.FillSampleValues;
  end;

begin
  RandSeed:=12345;
  Host:=TColorHost.Create(nil);
  try
    if Mode in [converted,fromOff] then
    begin
      if Kind=TBarSeries then S:=Sample(TLineSeries) else S:=Sample(TBarSeries);
      S.ColorEachPoint:=Mode=converted;
      ChangeSeriesType(S,Kind);
      if S.ClassType<>Kind then raise Exception.Create('Conversion unavailable');
      if S is TGISRaster then
      begin
        TGISRaster(S).Path:=ExpandFileName('dcu\Color\tiles');
        TGISRaster(S).SetBounds(-75,75,-179,179);
      end;
    end
    else S:=Sample(Kind);

    case Mode of
      off,onEach: S.ColorEachPoint:=Mode=onEach;
      explicitColor:
        begin
          S.ColorEachPoint:=True;
          for I:=0 to S.Count-1 do
            if not S.IsNull(I) then
              if Odd(I) then S.ValueColor[I]:={$IFDEF TESTFMX}TAlphaColors.Fuchsia{$ELSE}clFuchsia{$ENDIF}
              else S.ValueColor[I]:={$IFDEF TESTFMX}TAlphaColors.Aqua{$ELSE}clAqua{$ENDIF};
        end;
      multiple,multiEach:
        begin
          Other:=Sample(Kind);
          S.ColorEachPoint:=Mode=multiEach;
          Other.ColorEachPoint:=Mode=multiEach;
        end;
      paletteMode,rangeMode,plainEach:
        if S is TCustom3DPaletteSeries then
        begin
          S.ColorEachPoint:=True;
          with TCustom3DPaletteSeries(S) do
          begin
            UseColorRange:=Mode=rangeMode;
            UsePalette:=Mode=paletteMode;
            if UsePalette then CreateDefaultPalette;
          end;
        end
        else Exit;
      themed,themeOff,themeOn:
        begin
          ApplyChartTheme(TFlatTheme,Host.Plot);
          if Mode<>themed then S.ColorEachPoint:=Mode=themeOn;
        end;
      depthView: Host.Plot.View3D:=True;
    end;

    BeforeDraw:=S.ColorEachPoint;
    Snapshot(Host.Plot,ParamStr(2)+Cases[Mode]+'.png');
    Colors:='';
    for I:=0 to S.Count-1 do
    begin
      if I=12 then Break;
      Colors:=Colors+IntToHex(Integer(S.ValueColor[I]),8)+' ';
    end;
    Flags:='-';
    if S is TCustom3DPaletteSeries then
      with TCustom3DPaletteSeries(S) do
        Flags:=IntToStr(Ord(UseColorRange))+IntToStr(Ord(UsePalette));
    Writeln(Cases[Mode],#9,Ord(Initial),#9,Ord(BeforeDraw),#9,Ord(S.ColorEachPoint),#9,
            S.Count,#9,Host.Plot.SeriesCount,#9,Flags,#9,Trim(Colors));
  finally
    Host.Free;
  end;
end;

var Kind:TChartSeriesClass;
    Mode:TCase;
begin
  Application.Initialize;
  Kind:=SeriesType(ParamStr(1));
  if Kind=nil then
  begin
    Writeln('unavailable');
    Exit;
  end;
  for Mode:=Low(TCase) to High(TCase) do
    if (ParamStr(3)='') or (ParamStr(3)='all') or (ParamStr(3)=Cases[Mode]) then
    begin
      try
        Run(Kind,Mode);
      except
        on E:Exception do Writeln(Cases[Mode],#9,'error',#9,E.ClassName,' ',E.Message);
      end;
      Flush(Output);
    end;
end.
