program TriSurfaceTest;

{$APPTYPE CONSOLE}

uses
  System.SysUtils, System.Types, Vcl.Forms, Vcl.Graphics,
  VCLTee.Chart, VCLTee.TeeGDIPlus, VCLTee.TeeTriSurface,
  ColorFormVCL in 'ColorFormVCL.pas' {ColorHost};

procedure CheckGradient(Plot:TChart);
var
  S:TTriSurfaceSeries;
  B:TBitmap;

  procedure CheckPixel(Red,Green,Blue:Integer);
  var X,Y:Integer;
      RGB:TColor;
  begin
    X:=Round((Red*S.CalcXPos(0)+Green*S.CalcXPos(1)+Blue*S.CalcXPos(2))/100);
    Y:=Round((Red*S.CalcYPos(0)+Green*S.CalcYPos(1)+Blue*S.CalcYPos(2))/100);
    RGB:=B.Canvas.Pixels[X,Y];
    if (Abs((RGB and 255)-Round(2.55*Red))>10) or
       (Abs(((RGB shr 8) and 255)-Round(2.55*Green))>10) or
       (Abs(((RGB shr 16) and 255)-Round(2.55*Blue))>10) then
      raise Exception.CreateFmt('Unexpected gradient at %d,%d: %s',[X,Y,IntToHex(RGB,8)]);
  end;

begin
  if not (Plot.Canvas is TGDIPlusCanvas) then
    raise Exception.Create('GDI+ canvas required');
  S:=TTriSurfaceSeries.Create(Plot);
  S.ParentChart:=Plot;
  S.AddXYZ(0,0,0,'',clRed);
  S.AddXYZ(10,0,1,'',clLime);
  S.AddXYZ(5,10,10,'',clBlue);
  B:=Plot.TeeCreateBitmap(clWhite,Plot.GetRectangle);
  try
    CheckPixel(80,10,10);
    CheckPixel(10,80,10);
    CheckPixel(10,10,80);
    CheckPixel(33,33,34);
  finally
    B.Free;
  end;
end;

var Host:TColorHost;
begin
  Application.Initialize;
  Host:=TColorHost.Create(nil);
  try
    CheckGradient(Host.Plot);
    Writeln('OK  GDI+ TriSurface RGB');
  finally
    Host.Free;
  end;
end.
