unit BI.Tests.SQLRoundTrip;

interface

procedure RunSQLRoundTrips(out Passed,Failed:Integer; out Errors:String);

implementation
uses
  System.SysUtils, BI.Arrays, BI.DataItem, BI.DataSource, BI.Compare,
  BI.Query, BI.Summary, BI.SQL, BI.Tests.SelectSamples, BI.Tests.SummarySamples;

procedure RunSQLRoundTrips(out Passed,Failed:Integer; out Errors:String);
  function SourceFor(const I:Integer):TDataItem;
  begin
    case I of
      22: result:=Samples.Movies;
      24: result:=Samples.SumData1['Sum of Quantity'];
      26: result:=Samples.SumData2['Count of Quantity'];
      27: result:=Samples.SumData3['Count of Quantity'];
      28: result:=Samples.Movies['movies'];
    else
      result:=Samples.Demo;
    end;
  end;

  procedure Run(const Family:String; const I:Integer);
  var Provider : TDataProvider;
      Source,Expected,Actual : TDataItem;
      SQL,Reason : String;
      Q : TBIQuery;
      S : TSummary;
      M : TMeasure;
  begin
    try
      Source:=Samples.Demo;
      if Family='Select' then
      begin
        Provider:=TSelectSamples.CreateSelect(nil,I);
        Source:=SourceFor(I);
      end
      else if Family='Summary' then
         Provider:=Samples.CreateSummary(nil,I)
      else if (Family='Aggregate') or (Family='Sorted') then
      begin
        S:=TSummary.Create(nil);
        try
          S.AddGroupBy(Source['"Order Details"']['OrderID']);
          M:=S.AddMeasure(Source['"Order Details"']['Quantity'],TAggregate(I));
          if M.Aggregate=TAggregate.Percentile then
             M.Percentile:=25;
          if Family='Sorted' then
             S.SortBy.Add(Source['"Order Details"']['OrderID'],False);
          Provider:=S;
        except
          S.Free;
          raise;
        end;
      end
      else
      begin
        Q:=TBIQuery.Create(nil);
        try
          if Family='QueryAggregate' then
          begin
            Q.Style:=TQueryStyle.Summary;
            Q.Dimensions.Add(Source['"Order Details"']['OrderID']);
            Q.Measures.Add(Source['"Order Details"']['Quantity'],TAggregate(I));
          end
          else
          begin
            Q.Style:=TQueryStyle.Select;
            Q.Dimensions.Add(Source['Customers']['Country']);
            Q.Distinct:=I=1;
            Q.MaxRows:=5;
            Q.StartRow:=2;
          end;
          Provider:=Q;
        except
          Q.Free;
          raise;
        end;
      end;

      Expected:=TDataItem.Create(Provider);
      try
        Expected.Load(Expected.AsTable);
        SQL:=TBISQL.From(Provider);
        if SQL='' then
           raise Exception.Create('Empty SQL');

        Actual:=TBISQL.From(Source,SQL);
        try
          if Actual=nil then
             raise Exception.Create('No SQL result');
          Actual.Load(Actual.AsTable);
          if not TDataCompare.Same(Expected,Actual,Reason) then
             raise Exception.Create(Reason);
          Inc(Passed);
        finally
          Actual.Free;
        end;
      finally
        Expected.Free;
      end;
    except
      on E:Exception do
      begin
        Inc(Failed);
        Errors:=Errors+Format('%s %d %s %s | %s',[Family,I,E.ClassName,E.Message,SQL])+sLineBreak;
      end;
    end;
  end;

var I : Integer;
begin
  Passed:=0;
  Failed:=0;
  Errors:='';
  for I:=0 to TSelectSamples.Count-1 do
      Run('Select',I);
  for I:=0 to Samples.Count-1 do
      Run('Summary',I);
  for I:=0 to 1 do
      Run('BIQuery',I);
  for I:=Ord(Low(TAggregate)) to Ord(High(TAggregate)) do
  begin
    Run('Aggregate',I);
    Run('QueryAggregate',I);
  end;
  Run('Sorted',Ord(TAggregate.Sum));
end;

end.
