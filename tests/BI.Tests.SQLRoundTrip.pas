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

  procedure CheckResult(const Expected,Actual:TDataItem);
  var Reason:String;
  begin
    try
      if not TDataCompare.Same(Expected,Actual,Reason) then
         raise Exception.Create(Reason);
    finally
      Actual.Free;
    end;
  end;

  procedure Inverse(const Source:TDataItem; const SQL:String);
  var Original,Query:TBIQuery;
      Expected:TDataItem;
      Generated:String;
  begin
    try
      Expected:=TBISQL.From(Source,SQL);
      try
        Expected.Load(True);
        Query:=TBIQuery.Create(nil);
        try
          Original:=TBIQuery.Create(nil);
          try
            Original.Parse(Source,SQL);
            CheckResult(Expected,Original.Calculate);
            Query.Assign(Original);
          finally
            Original.Free;
          end;
          CheckResult(Expected,Query.Calculate);
          CheckResult(Expected,Query.Calculate);
          Generated:=TBISQL.From(Query);
          CheckResult(Expected,TBISQL.From(Source,Generated));
          Inc(Passed);
        finally
          Query.Free;
        end;
      finally
        Expected.Free;
      end;
    except
      on E:Exception do
      begin
        Inc(Failed);
        Errors:=Errors+SQL+' | '+Generated+' | '+E.ClassName+' '+E.Message+sLineBreak;
      end;
    end;
  end;

  procedure Native(const Source:TDataItem);
  var Summary:TSummary;
      Query:TBIQuery;
      Data,Revenue,Cost:TDataItem;
      SQL:String;
  begin
    try
      Summary:=TSummary.Create(nil);
      Query:=TBIQuery.Create(nil);
      try
        Revenue:=Source['Amount'];
        Cost:=Source['Cost'];
        Summary.AddGroupBy(Source['Region']);
        Summary.AddMeasure(Revenue,TAggregate.Sum).Name:='Revenue';
        Summary.AddMeasure(Cost,TAggregate.Sum).Name:='Expenses';
        Summary.Calculated.Add('Profit','Revenue - Expenses');
        Summary.Calculated.Add('Margin','100 * Profit / Revenue');
        Summary.Having.Add('Profit > 5');
        Summary.Having.Add('Margin < 80');
        Data:=Summary.Calculate;
        try
          if (Data.Count<>1) or (Data['Region'].TextData[0]<>'B') or
             (Data['Profit'].NumberAt(0)<>15) or (Data['Margin'].NumberAt(0)<>75) then
             raise Exception.Create('Wrong profit or margin');

          Query.Dimensions.Add(Source['Region']);
          Query.Measures.Add(Revenue,TAggregate.Sum).Alias:='Revenue';
          Query.Measures.Add(Cost,TAggregate.Sum).Alias:='Expenses';
          Query.Calculated.Add('Profit','Revenue - Expenses');
          Query.Calculated.Add('Margin','100 * Profit / Revenue');
          Query.Having.Add('Profit > 5');
          Query.Having.Add('Margin < 80');
          CheckResult(Data,Query.Calculate);
          SQL:=TBISQL.From(Query);
          CheckResult(Data,TBISQL.From(Source,SQL));
          Query.Assign(Summary);
          CheckResult(Data,Query.Calculate);
          CheckResult(Data,Summary.Calculate);
          Inc(Passed);
        finally
          Data.Free;
        end;
      finally
        Query.Free;
        Summary.Free;
      end;
    except
      on E:Exception do
      begin
        Inc(Failed);
        Errors:=Errors+'Native | '+SQL+' | '+E.ClassName+' '+E.Message+sLineBreak;
      end;
    end;
  end;

  procedure NativeOptions(const Source:TDataItem);
  var Query:TBIQuery;
      Data:TDataItem;
      SQL:String;

    procedure Verify;
    begin
      SQL:=TBISQL.From(Query);
      CheckResult(Data,TBISQL.From(Source,SQL));
      CheckResult(Data,Query.Calculate);
      Inc(Passed);
    end;

  begin
    Query:=TBIQuery.Create(nil);
    try
      try
        Query.Dimensions.Add(Source['Region'],TDimensionStyle.Row);
        Query.Dimensions.Add(Source['Cost'],TDimensionStyle.Column);
        Query.Measures.Add(Source['Amount'],TAggregate.Sum).Alias:='Total';
        Data:=Query.Calculate;
        try
          Verify;
          if (Pos(' ROWS',UpperCase(SQL))=0) or (Pos(' COLUMNS',UpperCase(SQL))=0) then
             raise Exception.Create('Missing dimension layout');
          if Data['Total'].Items[0].Items[1].NumberAt(1)<>20 then
             raise Exception.Create('Wrong pivot cell');
        finally
          Data.Free;
        end;

        Query.Clear;
        Query.Measures.AddPercentile(Source['Amount'],25).Alias:='P25';
        Query.Measures.AddGroupConcat(Source['Region'],'|').Alias:='Regions';
        Data:=Query.Calculate;
        try
          if (Data['P25'].NumberAt(0)<>5) or (Data['Regions'].TextData[0]<>'A|A|B') then
             raise Exception.Create('Wrong aggregate parameters');
          Verify;
        finally
          Data.Free;
        end;

        Query.Clear;
        Query.Dimensions.Add(Source['Amount']).Alias:='Price';
        Query.SortBy.AddExpression(Source,'Amount + Cost',False);
        Data:=Query.Calculate;
        try
          if Data['Price'].NumberAt(0)<>20 then raise Exception.Create('Wrong sort');
          Verify;
        finally
          Data.Free;
        end;

        Query.Clear;
        Query.Dimensions.Add(Source,'Amount * 2').Alias:='Tier';
        Query.Measures.Add(Source['Cost'],TAggregate.Sum).Alias:='Total';
        Data:=Query.Calculate;
        try
          if (Data.Count<>3) or (Data['Tier'].NumberAt(0)<>4) then
             raise Exception.Create('Wrong calculated dimension');
          Verify;
        finally
          Data.Free;
        end;

        Query.Clear;
        Query.Dimensions.Add(Source['AreaKey']).Alias:='Area';
        Query.Measures.Add(Source['Amount'],TAggregate.Sum).Alias:='Total';
        Data:=Query.Calculate;
        try
          if Data.Count<>1 then raise Exception.Create('Unexpected null group');
          Verify;
        finally
          Data.Free;
        end;
        Query.Dimensions[0].IncludeNulls:=True;
        Data:=Query.Calculate;
        try
          if Data.Count<>2 then raise Exception.Create('Missing null group');
          Verify;
        finally
          Data.Free;
        end;
      except
        on E:Exception do
        begin
          Inc(Failed);
          Errors:=Errors+'Options | '+SQL+' | '+E.ClassName+' '+E.Message+sLineBreak;
        end;
      end;
    finally
      Query.Free;
    end;
  end;

  procedure AdditionalChecks;
  var Source:TDataItem;
  begin
    Source:=TDataItem.Create(True);
    try
      Source.Name:='Sales';
      Source.Items.Add('Region',TDataKind.dkText);
      Source.Items.Add('Amount',TDataKind.dkInt32);
      Source.Items.Add('Cost',TDataKind.dkInt32);
      Source.Items.Add('AreaKey',TDataKind.dkText);
      Source.Append(['A',2,1,'X']);
      Source.Append(['A',8,5,'X']);
      Source.Append(['B',20,5,'Y']);
      Source['AreaKey'].Missing[2]:=True;

      Native(Source);
      Inverse(Source,'select Amount as Price');
      Inverse(Source,'select Region, sum(Amount) as Total group by Region');
      Inverse(Source,'select Region, sum(Amount) group by Region having {Sum of Amount} > 12');
      Inverse(Source,'select Region, sum(Amount) group by Region limit 1 offset 1');
      Inverse(Source,'select sum(Amount)/count(*) as Ratio');
      Inverse(Source,'select percentile(Amount,25)');
      Inverse(Source,'select group_concat(Region,''|'')');
      Inverse(Source,'select Amount limit 0');
      Inverse(Source,'select Amount where Region like ''A%''');
      Inverse(Source,'select Amount where Amount in (2,8)');
      Inverse(Source,'select Amount where Amount between 2 and 8');
      Inverse(Source,'select Amount where Amount is not null');
      Inverse(Source,'select Region, sum(Amount) as Total group by Region having Total>12 order by Total desc');
      Inverse(Source,'select Region as Area, sum(Amount) as Total group by Region');
      Inverse(Source,'select sum(Amount * Cost) as Weighted');
      Inverse(Source,'select case when Amount>5 then 1 else 0 end as Flag');
      Inverse(Source,'select Region, sum(Amount)/count(*) as AvgPrice group by Region having count(*)>0 order by AvgPrice desc limit 1');
      Inverse(Source,'select Amount+Cost as Gross order by Amount+Cost desc');
      Inverse(Source,'select Region, sum(Amount) as SalesTotal group by Region limit 0');
      Inverse(Source,'select Amount*2 as Tier, sum(Cost) as Total group by Tier');
      Inverse(Source,'select sum(Amount)-sum(Cost) as Profit, 100*(sum(Amount)-sum(Cost))/sum(Amount) as Margin');
      Inverse(Source,'select sum(Amount) as Total group by Region, Cost columns');
      Inverse(Source,'select sum(Amount) group by Region COLUMNS, Cost ROWS');
      Inverse(Source,'select sum(Amount) group by Region ROWS, Cost ROWS');
      Inverse(Source,'select sum(Amount), count(*) group by Region columns, Cost columns');
      Inverse(Source,'select Region as Area, sum(Amount) as Total group by Area, Cost columns');
      Inverse(Source,'select sum(Amount) group by BI_ROWS(Region), BI_ITEMS(Cost)');
      Inverse(Source,'select sum(Amount) group by BI_ROWS(Region), Cost');
      NativeOptions(Source);
    finally
      Source.Free;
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
  AdditionalChecks;
end;

end.
