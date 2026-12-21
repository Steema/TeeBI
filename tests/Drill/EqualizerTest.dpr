program EqualizerTest;

{$APPTYPE CONSOLE}

uses
  System.SysUtils, System.UITypes,
  {$IFDEF FMX}
  FMX.Forms, FMX.Graphics, FMXTee.Chart, FMXTee.Engine, FMXTee.Series.Equalizer,
  ColorFormFMX in 'ColorFormFMX.pas' {ColorHost};
  {$ELSE}
  Vcl.Forms, Vcl.Graphics, VCLTee.Chart, VCLTee.TeEngine, VCLTee.TeeEqualizerSeries,
  ColorFormVCL in 'ColorFormVCL.pas' {ColorHost};
  {$ENDIF}

procedure Check(OK:Boolean; const Msg:string);
begin
  if not OK then raise Exception.Create(Msg);
end;

function HasPeak(B:TBitmap):Boolean;
var X,Y:Integer;
    {$IFDEF FMX}Pixels:TBitmapData;{$ENDIF}
begin
  Result:=True;
  {$IFDEF FMX}
  Check(B.Map(TMapAccess.Read,Pixels),'Cannot read bitmap');
  try
  {$ENDIF}
    for Y:=0 to B.Height-1 do
      for X:=0 to B.Width-1 do
        {$IFDEF FMX}
        if Pixels.GetPixel(X,Y)=TAlphaColors.Fuchsia then Exit;
        {$ELSE}
        if B.Canvas.Pixels[X,Y]=clFuchsia then Exit;
        {$ENDIF}
  {$IFDEF FMX}
  finally
    B.Unmap(Pixels);
  end;
  {$ENDIF}
  Result:=False;
end;

procedure Test(Plot:TChart);
var S:TEqualizerSeries;

  procedure Frame(Expected:Integer);
  var B:TBitmap;
  begin
    B:=Plot.TeeCreateBitmap({$IFDEF FMX}TAlphaColors.White{$ELSE}clWhite{$ENDIF},Plot.GetRectangle);
    try
      Check(Plot.SeriesCount=2,'Unexpected auxiliary series count');
      Check(S.HighMarker.Count=S.Count,'Unexpected marker count');
      if S.Count>0 then
        Check(S.HighMarker.YValues[0]=Expected,'Incorrect peak after draw');
      Check(HasPeak(B)=(S.Count>0),'Peak visibility');
    finally
      B.Free;
    end;
  end;

begin
  S:=TEqualizerSeries.Create(Plot);
  S.ParentChart:=Plot;
  S.HighMarker.Color:={$IFDEF FMX}TAlphaColors.Fuchsia{$ELSE}clFuchsia{$ENDIF};
  S.Add(60);
  S.Add(100);
  Frame(60);
  S.DegradeHigh:=True;
  S.DownStep:=5;
  S.YValues[0]:=30;
  Frame(55);
  Frame(50);
  S.Clear;
  Frame(0);
  S.Add(70);
  S.Add(90);
  Frame(70);
end;

var Host:TColorHost;
begin
  Application.Initialize;
  Host:=TColorHost.Create(nil);
  try
    Test(Host.Plot);
    Writeln('OK  Equalizer first draw, peak decay, clear and refill');
  finally
    Host.Free;
  end;
end.
