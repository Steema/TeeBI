program ImportEurostat;
{$APPTYPE CONSOLE}

// Download this JSON-stat response and pass its filename from tests/Drill.
// https://ec.europa.eu/eurostat/api/dissemination/statistics/1.0/data/tour_occ_nim?lang=en&unit=NR&nace_r2=I551-I553&c_resid=TOTAL&geo=ES&geo=IT&geo=FR&geo=PT&geo=DE&sinceTimePeriod=2015-01&untilTimePeriod=2024-12
uses System.SysUtils, System.Classes, System.IOUtils, System.JSON,
     BI.Arrays, BI.DataItem, BI.Persist;

procedure Run;
var Root,Geo,Months,Values,Flags:TJSONObject;
    Country,Month:TJSONPair;
    DB,Countries,Tourism,Code,Name,Key,Period,Nights,Flag:TDataItem;
    C,M,R:Integer;
    Id:string;
begin
  Root:=TJSONObject.ParseJSONValue(TFile.ReadAllText(ParamStr(1),TEncoding.UTF8)) as TJSONObject;
  if Root=nil then raise Exception.Create('Invalid JSON');
  DB:=TDataItem.Create(False);
  try
    Geo:=Root.GetValue<TJSONObject>('dimension.geo.category');
    Months:=Root.GetValue<TJSONObject>('dimension.time.category.index');
    Values:=Root.GetValue<TJSONObject>('value');
    Flags:=Root.GetValue('status') as TJSONObject;
    if (Root.GetValue('size').ToJSON<>'[1,1,1,1,5,120]') or
       (Root.GetValue('id').ToJSON<>'["freq","c_resid","unit","nace_r2","geo","time"]') or
       (Values.Count<>600) then raise Exception.Create('Expected five complete monthly series');

    DB.Name:='Eurostat';
    Countries:=TDataItem.Create(True);
    DB.Items.Add(Countries);
    Countries.Name:='Countries';
    Code:=Countries.Items.Add('Code',dkText);
    Code.Primary:=True;
    Name:=Countries.Items.Add('Country',dkText);
    Countries.Resize(5);
    Tourism:=TDataItem.Create(True);
    DB.Items.Add(Tourism);
    Tourism.Name:='Tourism';
    Period:=Tourism.Items.Add('Period',dkDateTime);
    Key:=Tourism.Items.Add('CountryCode',dkText);
    Key.Master:=Code;
    Nights:=Tourism.Items.Add('Nights',dkInt64);
    Nights.Additivity:=daAdditive;
    Flag:=Tourism.Items.Add('Status',dkText);
    Tourism.Resize(Values.Count);

    for Country in Geo.GetValue<TJSONObject>('index') do
    begin
      C:=StrToInt(Country.JsonValue.Value);
      Code.TextData[C]:=Country.JsonString.Value;
      Name.TextData[C]:=Geo.GetValue<TJSONObject>('label').GetValue(Code.TextData[C]).Value;
      for Month in Months do
      begin
        M:=StrToInt(Month.JsonValue.Value);
        R:=C*Months.Count+M;
        Id:=IntToStr(R);
        Key.TextData[R]:=Code.TextData[C];
        Period.DateTimeData[R]:=EncodeDate(StrToInt(Copy(Month.JsonString.Value,1,4)),
                                          StrToInt(Copy(Month.JsonString.Value,6,2)),1);
        Nights.Int64Data[R]:=StrToInt64(Values.GetValue(Id).Value);
        if (Flags<>nil) and (Flags.GetValue(Id)<>nil) then
          Flag.TextData[R]:=Flags.GetValue(Id).Value
        else Flag.TextData[R]:='Unflagged';
      end;
    end;
    TStore.Save(DB,'..\..\sampledata\Eurostat');
    Writeln('Eurostat ',Tourism.Count,' rows, updated ',Root.GetValue('updated').Value);
  finally
    DB.Free;
    Root.Free;
  end;
end;

begin
  try
    Run;
  except
    on E:Exception do begin Writeln(E.Message); ExitCode:=1; end;
  end;
end.
