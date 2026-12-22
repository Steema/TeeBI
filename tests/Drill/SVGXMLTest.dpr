program SVGXMLTest;

{$APPTYPE CONSOLE}

uses System.SysUtils, System.Classes,
  {$IFDEF TESTFMX}
  FMX.Forms, FMXTee.Chart, FMXTee.Canvas.SVG;
  {$ELSE}
  Vcl.Forms, VCLTee.Chart, VCLTee.TeeSVGCanvas;
  {$ENDIF}

type
  TProbe = class
    Chart: TChart;
    procedure Draw(Sender: TObject);
  end;

procedure TProbe.Draw(Sender: TObject);
const Grouped='28'#0'318'#0'144.651';
      Plain='28318144.651';
begin
  if (Chart.Canvas.TextWidth(Grouped)<>Chart.Canvas.TextWidth(Plain)) or
     (Chart.Canvas.TextSize(Grouped).X<>Chart.Canvas.TextSize(Plain).X) then
    raise Exception.Create('SVG measures truncated numeric marks');
  Chart.Canvas.TextOut(10,10,'500'+#0+'000'+#1#11#12#31#$FFFE#$FFFF+
    #$D800+'X'+#$DC00+#$D83D#$DE00+'<&>'+ #9#10#13+'END');
end;

var
  Probe: TProbe;
  Exporter: TSVGExportFormat;
  Lines: TStringList;
begin
  Application.Initialize;
  Probe:=TProbe.Create;
  try
    Probe.Chart:=TChart.Create(nil);
    try
      Probe.Chart.OnAfterDraw:=Probe.Draw;
      Exporter:=TSVGExportFormat.Create;
      try
        Exporter.Panel:=Probe.Chart;
        Lines:=Exporter.SVG;
        try
          Lines.SaveToFile(ChangeFileExt(ParamStr(0),'.svg'),TEncoding.UTF8);
          if Pos('500000X&#128512;&lt;&amp;&gt;&#9;&#10;&#13;END',Lines.Text)=0 then
            raise Exception.Create('Invalid SVG text');
          Writeln('SVG XML OK');
        finally
          Lines.Free;
        end;
      finally
        Exporter.Free;
      end;
    finally
      Probe.Chart.Free;
    end;
  finally
    Probe.Free;
  end;
end.
