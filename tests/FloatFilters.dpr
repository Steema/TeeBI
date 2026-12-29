program FloatFilters;
{$APPTYPE CONSOLE}
uses SysUtils, Diagnostics, BI.Arrays, BI.DataItem, BI.Expression, BI.Expressions, BI.SQL;

const Rows=100000;
      Runs=50;

procedure Measure(const Kind:TDataKind; const LabelText:String);
var Data,Col:TDataItem;
    I:Integer;
    V:Double;

  procedure Check(const S:String; const Expected:Integer; const N:Integer=1);
  var E:TExpression;
      H:TDataHops;
      Timer:TStopwatch;
      R,J,Hits:Integer;
  begin
    E:=TDataFilter.FromString(Data,TSQLParser.FilterExpression(S),nil);
    H:=TDataHops.Create;
    try
      H.Main:=Data;
      H.Add(E,False);
      H.Init;
      H.PrepareFilter(E);
      Timer:=TStopwatch.StartNew;
      for R:=1 to N do
      begin
        Hits:=0;
        for J:=0 to Rows-1 do
        begin
          H.Invalidate(J);
          if H.Passes(E,J) then Inc(Hits);
        end;
        if Hits<>Expected then raise Exception.CreateFmt('%s got %d expected %d',[S,Hits,Expected]);
      end;
      Timer.Stop;
      if N>1 then Writeln(LabelText,' ',S,' ',Timer.Elapsed.TotalMilliseconds/N:0:3,' ms');
    finally
      H.Free;
      E.Free;
    end;
  end;

begin
  Data:=TDataItem.Create(True);
  try
    Col:=Data.Items.Add('x',Kind);
    Data.Resize(Rows);
    for I:=0 to Rows-1 do
    begin
      V:=((Int64(I)*7919) mod Rows)*0.25;
      if Kind=dkSingle then Col.SingleData[I]:=V else Col.DoubleData[I]:=V;
    end;
    Check('x>=12500.25',49999,Runs);
    Check('(x>=12500.25) AND (x<=12600.5)',402,Runs);
    Check('x BETWEEN 12500.25 AND 12600.5',402,Runs);
    Check('x NOT BETWEEN 12500.25 AND 12600.5',Rows-402);
    Check('x=0.25',1);
    Check('x<>0.25',Rows-1);
    Check('x>1',Rows-5);
    Check('x<0.25',1);
    Check('x BETWEEN 1 AND 1.5',3);
    Col.Missing[0]:=True;
    Check('x BETWEEN 0.0 AND 0.5',2);
  finally
    Data.Free;
  end;
end;

begin
  try
    FormatSettings.DecimalSeparator:='.';
    Measure(dkSingle,'Single');
    Measure(dkDouble,'Double');
  except
    on E:Exception do
    begin
      Writeln(ErrOutput,E.Message);
      ExitCode:=1;
    end;
  end;
end.
