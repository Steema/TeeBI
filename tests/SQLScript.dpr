program SQLScript;
{$APPTYPE CONSOLE}
uses SysUtils, Diagnostics, BI.DataItem, BI.SQL.Script;

var MarkNulls,Timings:Boolean;
    Timer:TStopwatch;

procedure PrintResult(const Data:TDataItem);
var I,J:Integer;
begin
  for I:=0 to Data.Count-1 do
  begin
    for J:=0 to Data.Items.Count-1 do
    begin
      if J>0 then Write('|');
      if Data.Items[J].Missing[I] then
      begin
        if MarkNulls then Write('<NULL>');
      end
      else if Data.Items[J].Kind=dkDateTime then
         Write(TSQLScript.ISOText(Data.Items[J].DateTimeData[I]))
      else if Data.Items[J].Kind=dkBoolean then Write(Ord(Data.Items[J].BooleanData[I]))
      else Write(Data.Items[J].DataToString(I));
    end;
    Writeln;
  end;
  if Timings then Writeln(ErrOutput,'result_ms ',Timer.Elapsed.TotalMilliseconds:0:6);
end;

begin
  try
    MarkNulls:=(ParamCount=2) and (ParamStr(2)='--mark-nulls');
    Timings:=(ParamCount=2) and (ParamStr(2)='--timings');
    MarkNulls:=MarkNulls or Timings;
    if (ParamCount<>1) and not MarkNulls then raise Exception.Create('Usage: SQLScript file.sql [--mark-nulls|--timings]');
    FormatSettings.DecimalSeparator:='.';
    Timer:=TStopwatch.StartNew;
    TSQLScript.ExecuteFile(ParamStr(1),PrintResult);
    Writeln(ErrOutput,Timer.ElapsedMilliseconds,' ms');
  except
    on E:Exception do
    begin
      Writeln(ErrOutput,E.Message);
      ExitCode:=1;
    end;
  end;
end.
