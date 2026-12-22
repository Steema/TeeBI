program ImportGEBCO;
{$APPTYPE CONSOLE}

// GEBCO Compilation Group (2020), GEBCO 2020 Grid, sampled via NOAA ERDDAP.
// https://coastwatch.pfeg.noaa.gov/erddap/griddap/GEBCO_2020.csv?elevation%5B(27.9):5:(28.65)%5D%5B(-16.95):5:(-16.1)%5D
// Run in tests/Drill with the above CSV as argument. Not for navigation.
uses System.SysUtils, System.Classes, BI.Analyzer, BI.Arrays, BI.DataItem, BI.Persist;

procedure Run;
var Table,X,Y,Z:TDataItem;
    Lines:TStringList;
    Fields:TArray<string>;
    R:Integer;
    FS:TFormatSettings;
begin
  FS:=TFormatSettings.Invariant;
  Lines:=TStringList.Create;
  Table:=TDataItem.Create(True);
  try
    Lines.LoadFromFile(ParamStr(1));
    if (Lines.Count<6) or (Lines[0]<>'latitude,longitude,elevation') or
       (Lines[1]<>'degrees_north,degrees_east,m') then
      raise Exception.Create('Expected NOAA elevation CSV in metres');
    Table.Name:='Tenerife';
    X:=Table.Items.Add('Longitude',dkDouble);
    Y:=Table.Items.Add('Latitude',dkDouble);
    Z:=Table.Items.Add('Elevation',dkInt32);
    Table.Resize(Lines.Count-2);
    for R:=0 to Table.Count-1 do
    begin
      Fields:=Lines[R+2].Split([',']);
      if Length(Fields)<>3 then raise Exception.CreateFmt('Invalid row %d',[R+3]);
      X.DoubleData[R]:=StrToFloat(Fields[1],FS);
      Y.DoubleData[R]:=StrToFloat(Fields[0],FS);
      Z.Int32Data[R]:=StrToInt(Fields[2]);
    end;
    if not TBIAnalyzer.FormsGrid(X,Y) then raise Exception.Create('Incomplete grid');
    TStore.Save(Table,'..\..\sampledata\GEBCO');
    Writeln(Table.Count,' elevations');
  finally
    Table.Free;
    Lines.Free;
  end;
end;

begin
  try
    Run;
  except
    on E:Exception do begin Writeln(E.Message); ExitCode:=1; end;
  end;
end.
