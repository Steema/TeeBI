{*********************************************}
{  TeeBI Software Library                     }
{  TESTS SQL parser                           }
{  Copyright (c) 2015-2026 by Steema Software }
{  All Rights Reserved                        }
{*********************************************}
unit BI.Tests.SQLParser;

interface

uses
  BI.Arrays, BI.DataItem, DUnitX.TestFramework,
  BI.SQL, BI.DataSource, BI.Persist, BI.Summary;

type
  [TestFixture]
  TSQLParser_Test=class(TObject)
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;

    [Test]
    procedure SimpleSelect;
    [Test]
    procedure SimpleSummary;
    [Test]
    procedure SimpleWhere;
    [Test]
    procedure DateIntervals;
    [Test]
    procedure InvalidIntervals;
    [Test]
    procedure CompactExpressionList;
    [Test]
    procedure RejectsTrailingComma;
    [Test]
    procedure RejectsInvalidLimit;
    [Test]
    procedure RejectsInvalidSortModifier;
    [Test]
    procedure RejectsMalformedSummarySort;
    [Test]
    [TestCase('Ascending','ascending,A,C,2,1')]
    [TestCase('Descending','descending,C,A,1,2')]
    procedure SortsGroupedSummary(const Direction,FirstGroup,LastGroup:String;
                                  const FirstCount,LastCount:Integer);
    [Test]
    procedure SortDistinctExpressionByAlias;
    [Test]
    procedure WhereUsesSelectAlias;
    [Test]
    procedure SelectAliasesInExpressions;
    [Test]
    procedure NestedExpressionsInSelectWhereAndSort;
    [Test]
    [TestCase('Standalone SQL','False,sqrt(sqr((Quantity * UnitPrice) - (2 + 3)))')]
    [TestCase('TBIQuery','True,sqrt(sqr((Quantity * UnitPrice) - (2 + 3)))')]
    [TestCase('Spaced arithmetic','False,(Quantity * UnitPrice) - (2 + 3)')]
    procedure SortsByNestedExpression(const UseQuery:Boolean; const SortExpression:String);
    [Test]
    procedure NestedExpressionsInGroupByAndHaving;
    [Test]
    procedure NumericRoundingFunctions;
    [Test]
    procedure LogarithmBases;
    [Test]
    procedure RejectsDuplicateSelectAlias;
    [Test]
    [TestCase('Empty WHERE','where')]
    [TestCase('Empty GROUP BY','group by')]
    [TestCase('Empty SORT BY','sort by')]
    [TestCase('Empty HAVING','having')]
    [TestCase('Duplicate LIMIT','limit 10 limit 20')]
    [TestCase('Duplicate sort aliases','sort by City order by City')]
    procedure RejectsMalformedClause(const Clause:String);
    [Test]
    procedure AggregateDivision;
    [Test]
    procedure NestedSelect;
    [Test]
    procedure SummaryHaving;
    [Test]
    procedure SummaryHavingUsesMeasureAlias;
    [Test]
    procedure StatisticalAggregates;
    [Test]
    procedure GroupedPercentileRoundTrip;

    [Test]
    procedure Summary;
    [Test]
    procedure ParseAll;
    [Test]
    procedure CompareNestedItems;
    [Test]
    procedure ScalarSubqueries;
  end;

implementation

uses
  System.SysUtils, System.DateUtils, BI.Expression, BI.Compare, BI.Query, BI.Tests.SummarySamples, BI.Tests.SQLRoundTrip;

{ TSQLParser_Test }

procedure TSQLParser_Test.Setup;
begin
end;

procedure TSQLParser_Test.DateIntervals;
var Source,Dates,Data:TDataItem;
    Stamp:TDateTime;
    Filter,Cloned:TExpression;
begin
  Source:=TDataItem.Create(True);
  try
    Dates:=Source.Items.Add('OrderDate',dkDateTime);
    Source.Resize(3);
    Stamp:=EncodeTime(13,25,30,0);
    Dates.DateTimeData[0]:=EncodeDate(2024,1,31)+Stamp;
    Dates.DateTimeData[1]:=EncodeDate(2024,2,29)+Stamp;
    Dates.DateTimeData[2]:=EncodeDate(2023,12,31)+Stamp;
    Data:=TBISQL.From(Source,'select OrderDate + interval 1 month as M, '+
      'OrderDate + INTERVAL 1 YEAR as Y, OrderDate - INTERVAL 1 quarter as Q, '+
      'OrderDate + INTERVAL 2 days - INTERVAL 3 hours as H, '+
      'OrderDate + INTERVAL 1 MINUTE - INTERVAL 5 SECOND + INTERVAL 25 MILLISECOND as T');
    try
      Data.Load(Data.AsTable);
      Assert.IsTrue(Data[0].Kind=dkDateTime,'date type');
      Assert.IsTrue(Data[0].DateTimeData[0]=Dates.DateTimeData[1],'month end');
      Assert.IsTrue(SameDateTime(Data[1].DateTimeData[1],EncodeDate(2025,2,28)+Stamp),'leap year');
      Assert.IsTrue(SameDateTime(Data[2].DateTimeData[2],EncodeDate(2023,9,30)+Stamp),'quarter end');
      Assert.IsTrue(SameDateTime(Data[3].DateTimeData[0],EncodeDate(2024,2,2)+EncodeTime(10,25,30,0)), 'chained day and hour');
      Assert.IsTrue(SameDateTime(Data[4].DateTimeData[0],EncodeDate(2024,1,31)+EncodeTime(13,26,25,25)),'time units');
    finally
      Data.Free;
    end;

    Dates.DateTimeData[0]:=Now-12;
    Dates.DateTimeData[1]:=Now-3;
    Dates.DateTimeData[2]:=Now+1;
    Data:=TBISQL.From(Source,'select OrderDate where OrderDate >= NOW - INTERVAL 1 WEEK AND OrderDate <= NOW');
    try
      Data.Load(Data.AsTable);
      Assert.AreEqual(1,Integer(Data.Count));
      Assert.IsTrue(Data[0].DateTimeData[0]=Dates.DateTimeData[1],'week filter');
    finally
      Data.Free;
    end;

    Data:=TBISQL.From(Source,'select OrderDate where OrderDate < (NOW - INTERVAL 7 DAY) OR OrderDate > NOW');
    try
      Data.Load(Data.AsTable);
      Assert.AreEqual(2,Integer(Data.Count));
    finally
      Data.Free;
    end;

    Data:=TBISQL.From(Source,'select OrderDate where OrderDate > NOW AND OrderDate < NOW + INTERVAL 1 YEAR');
    try
      Data.Load(Data.AsTable);
      Assert.AreEqual(1,Integer(Data.Count));
      Assert.IsTrue(Data[0].DateTimeData[0]=Dates.DateTimeData[2],'future filter');
    finally
      Data.Free;
    end;
  finally
    Source.Free;
  end;

  Filter:=TExpression.FromString('NOW + INTERVAL 1 YEAR');
  try
    Cloned:=TExpression.Clone(Filter);
    try
      Assert.AreEqual(Filter.ToString,Cloned.ToString);
      Assert.IsTrue(Filter.Value=Cloned.Value,'clone');
    finally
      Cloned.Free;
    end;
  finally
    Filter.Free;
  end;
end;

procedure TSQLParser_Test.InvalidIntervals;
  procedure Invalid(const S:String);
  begin
    Assert.WillRaise(
      procedure
      begin
        TExpression.FromString('NOW - INTERVAL '+S).Free;
      end,EExpressionParse);
  end;
begin
  Invalid('1');
  Invalid('DAY');
  Invalid('1.5 DAY');
  Invalid('1 DAYS2');
  Invalid('1 UNKNOWN');
  Invalid('999999999999 YEAR');
  Invalid('2147483647 DAY');
  Invalid('2147483647 WEEK');
  Assert.WillRaise(
    procedure
    begin
      TExpression.Evaluate('NOW + INTERVAL 10000 YEAR');
    end,EConvertError);
end;

procedure TSQLParser_Test.SimpleSelect;
var Data : TDataItem;
begin
  Data:=TBISQL.From(Samples.Demo,'select * from Customers');
  try
    Assert.IsNotNull(Data);

    Data.Load(Data.AsTable);

    Assert.IsTrue(Data.Count=91);
  finally
    Data.Free;
  end;
end;

procedure TSQLParser_Test.SimpleSummary;
const
  NinetyOne:Int64=91;

var Data : TDataItem;
begin
  Data:=TBISQL.From(Samples.Demo,'select count(*) from Customers');
  try
    Assert.IsNotNull(Data);

    Data.Load(Data.AsTable);

    Assert.AreEqual<Int64>(Data.Count,1);
    Assert.AreEqual(Data[0].Name,'Count of Customers');
    Assert.AreEqual<TDataKind>(Data[0].Kind,TDataKind.dkInt64);
    Assert.AreEqual<Int64>(Data[0].Int64Data[0],NinetyOne);
  finally
    Data.Free;
  end;
end;

procedure TSQLParser_Test.SimpleWhere;
var Data : TDataItem;
begin
  Data:=TBISQL.From(Samples.Demo,'select ProductName from Products where UnitPrice>100');
  try
    Assert.IsNotNull(Data);

    Data.Load(Data.AsTable);

    Assert.AreEqual<Int64>(Data.Count,2);
    Assert.AreEqual(Data[0].Name,'ProductName');
    Assert.AreEqual<TDataKind>(Data[0].Kind,TDataKind.dkText);

    Assert.AreEqual(Data[0].TextData[0],'Thuringer Rostbratwurst');
    Assert.AreEqual(Data[0].TextData[1],'Cote de Blaye');
  finally
    Data.Free;
  end;
end;

procedure TSQLParser_Test.CompactExpressionList;
var Data : TDataItem;
begin
  Data:=TBISQL.From(Samples.Demo,'select ProductName,UnitPrice from Products');
  try
    Assert.IsNotNull(Data);

    Data.Load(Data.AsTable);

    Assert.AreEqual<Int64>(Data.Count,77);
    Assert.AreEqual<Integer>(Data.Items.Count,2);
    Assert.AreEqual<String>(Data[0].Name,'ProductName');
    Assert.AreEqual<String>(Data[1].Name,'UnitPrice');
  finally
    Data.Free;
  end;
end;

procedure TSQLParser_Test.RejectsTrailingComma;
begin
  Assert.WillRaise(
    procedure
    var Data : TDataItem;
    begin
      Data:=TBISQL.From(Samples.Demo,'select ProductName, from Products');
      Data.Free;
    end,
    ESQLParser);
end;

procedure TSQLParser_Test.RejectsInvalidLimit;
begin
  Assert.WillRaise(
    procedure
    var Data : TDataItem;
    begin
      Data:=TBISQL.From(Samples.Demo,'select ProductName from Products limit many');
      Data.Free;
    end,
    ESQLParser);
end;

procedure TSQLParser_Test.AggregateDivision;

  function Evaluate(const Expression:String):Double;
  var Data : TDataItem;
  begin
    Data:=TBISQL.From(Samples.Demo['"Order Details"'],'select '+Expression);
    try
      Assert.IsNotNull(Data,Expression);
      Data.Load(Data.AsTable);
      Assert.AreEqual<Int64>(1,Data.Count,Expression);
      Assert.AreEqual<Integer>(1,Data.Items.Count,Expression);
      result:=Data[0].NumberAt(0);
    finally
      Data.Free;
    end;
  end;

var InsideSum, OutsideSum : Double;
begin
  InsideSum:=Evaluate('sum(quantity/3)');
  OutsideSum:=Evaluate('sum(quantity)/3');
  Assert.AreEqual(InsideSum,OutsideSum,1E-8);
end;

procedure TSQLParser_Test.SortDistinctExpressionByAlias;
const
  SQL='select distinct year(orders.orderdate) as O sort by O';

  procedure CheckOrder(const Query:String; const Descending:Boolean);
  var
    Data : TDataItem;
    Row : Integer;
  begin
    Data:=TBISQL.From(Samples.Orders,Query);
    try
      Assert.IsNotNull(Data,Query);
      Data.Load(Data.AsTable);
      Assert.AreEqual<Integer>(1,Data.Items.Count,Query);
      Assert.AreEqual('O',Data[0].Name,Query);
      Assert.AreEqual<Int64>(3,Data.Count,Query);
      for Row:=1 to Data.Count-1 do
          if Descending then
             Assert.IsTrue(Data[0].NumberAt(Row-1)>Data[0].NumberAt(Row),Query)
          else
             Assert.IsTrue(Data[0].NumberAt(Row-1)<Data[0].NumberAt(Row),Query);
    finally
      Data.Free;
    end;
  end;

begin
  CheckOrder(SQL,False);
  CheckOrder(SQL+' descending',True);
end;

procedure TSQLParser_Test.WhereUsesSelectAlias;
var Data : TDataItem;
begin
  Data:=TBISQL.From(Samples.Orders,
    'select distinct year(orders.orderdate) as O where o >= 1997 sort by O');
  try
    Assert.IsNotNull(Data);
    Data.Load(Data.AsTable);
    Assert.AreEqual<Int64>(2,Data.Count);
    Assert.AreEqual('O',Data[0].Name);
    Assert.AreEqual(1997.0,Data[0].NumberAt(0),0.0);
    Assert.AreEqual(1998.0,Data[0].NumberAt(1),0.0);
  finally
    Data.Free;
  end;
end;

procedure TSQLParser_Test.SelectAliasesInExpressions;
var Source, Data : TDataItem;
begin
  Source:=TDataItem.Create(True);
  try
    Source.Items.Add('Quantity',TDataKind.dkInt32);
    Source.Items.Add('UnitPrice',TDataKind.dkInt32);
    Source.Append([2,10]);
    Source.Append([3,12]);

    Data:=TBISQL.From(Source,
      'select Quantity * UnitPrice as Import, Import * 0.21 as IVA, Import + IVA as Total');
    try
      Data.Load(Data.AsTable);
      Assert.AreEqual<Int64>(2,Data.Count);
      Assert.AreEqual('Total',Data[2].Name);
      Assert.AreEqual(20.0,Data[0].NumberAt(0),1E-5);
      Assert.AreEqual(4.20,Data[1].NumberAt(0),1E-5);
      Assert.AreEqual(24.20,Data[2].NumberAt(0),1E-5);
      Assert.AreEqual(43.56,Data[2].NumberAt(1),1E-5);
    finally
      Data.Free;
    end;

    Data:=TBISQL.From(Source,'select Quantity * UnitPrice as Import, sqrt(Import) as Arrel');
    try
      Data.Load(Data.AsTable);
      Assert.AreEqual<Int64>(2,Data.Count);
      Assert.AreEqual('Arrel',Data[1].Name);
      Assert.AreEqual(Sqrt(20),Data[1].NumberAt(0),1E-5);
      Assert.AreEqual(6.0,Data[1].NumberAt(1),1E-5);
    finally
      Data.Free;
    end;
  finally
    Source.Free;
  end;
end;

procedure TSQLParser_Test.NestedExpressionsInSelectWhereAndSort;
var Source, Data : TDataItem;
begin
  Source:=TDataItem.Create(True);
  try
    Source.Items.Add('Quantity',dkInt32);
    Source.Items.Add('UnitPrice',dkInt32);
    Source.Append([2,10]);
    Source.Append([4,8]);
    Source.Append([3,12]);
    Source.Append([5,2]);
    Source.Append([1,2]);

    Data:=TBISQL.From(Source,
      'select Quantity as Units, sqrt(sqr((Units * (UnitPrice + 2)) - (Units * 2))) as Net '+
      'where (((Net > 30) and (abs(Units - 3) <= 1)) or ((UnitPrice = 2) and (Units < 5))) '+
      'sort by Net descending');
    try
      Data.Load;
      Assert.AreEqual<Int64>(3,Data.Count);
      Assert.AreEqual('Units',Data[0].Name);
      Assert.AreEqual('Net',Data[1].Name);
      Assert.AreEqual(3.0,Data[0].NumberAt(0),0.0);
      Assert.AreEqual(36.0,Data[1].NumberAt(0),1E-6);
      Assert.AreEqual(4.0,Data[0].NumberAt(1),0.0);
      Assert.AreEqual(32.0,Data[1].NumberAt(1),1E-6);
      Assert.AreEqual(1.0,Data[0].NumberAt(2),0.0);
      Assert.AreEqual(2.0,Data[1].NumberAt(2),1E-6);
    finally
      Data.Free;
    end;
  finally
    Source.Free;
  end;
end;

procedure TSQLParser_Test.SortsByNestedExpression(const UseQuery:Boolean;
  const SortExpression:String);
var Source, Data : TDataItem;
    Query : TBIQuery;
    SQL : String;
begin
  SQL:='select Quantity, UnitPrice where Quantity > 1 sort by '+
       SortExpression+' descending, UnitPrice ascending';
  Source:=TDataItem.Create(True);
  try
    Source.Items.Add('Quantity',dkInt32);
    Source.Items.Add('UnitPrice',dkInt32);
    Source.Append([2,10]);
    Source.Append([4,8]);
    Source.Append([3,12]);
    Source.Append([6,6]);
    Source.Append([1,100]);

    Query:=nil;
    try
      if UseQuery then
      begin
        Query:=TBIQuery.Create(nil);
        Query.Parse(Source,SQL);
        Data:=Query.Calculate;
      end
      else
         Data:=TBISQL.From(Source,SQL);
      try
        Data.Load;
        Assert.AreEqual<Int64>(4,Data.Count);
        Assert.AreEqual(2,Data.Items.Count);
        Assert.AreEqual(2,Source.Items.Count);
        Assert.AreEqual(2.0,Source['Quantity'].NumberAt(0),0.0);
        Assert.AreEqual(6.0,Data['Quantity'].NumberAt(0),0.0);
        Assert.AreEqual(3.0,Data['Quantity'].NumberAt(1),0.0);
        Assert.AreEqual(4.0,Data['Quantity'].NumberAt(2),0.0);
        Assert.AreEqual(2.0,Data['Quantity'].NumberAt(3),0.0);
      finally
        Data.Free;
      end;
    finally
      Query.Free;
    end;
  finally
    Source.Free;
  end;
end;

procedure TSQLParser_Test.NestedExpressionsInGroupByAndHaving;
var Source, Data : TDataItem;
begin
  Source:=TDataItem.Create(True);
  try
    Source.Items.Add('Quantity',dkInt32);
    Source.Items.Add('UnitPrice',dkInt32);
    Source.Append([2,10]);
    Source.Append([4,8]);
    Source.Append([3,12]);
    Source.Append([5,2]);

    Data:=TBISQL.From(Source,
      'select sum((UnitPrice + (3 - 3))) as Total group by floor((Quantity + (2 - 1)) / 2) '+
      'having ((sqrt(sqr(Total)) >= 10) and (Total < (5 * (3 + 2))))');
    try
      Data.Load;
      Assert.AreEqual<Int64>(2,Data.Count);
      Assert.AreEqual(1.0,Data[0].NumberAt(0),1E-6);
      Assert.AreEqual(10.0,Data['Total'].NumberAt(0),1E-6);
      Assert.AreEqual(2.0,Data[0].NumberAt(1),1E-6);
      Assert.AreEqual(20.0,Data['Total'].NumberAt(1),1E-6);
    finally
      Data.Free;
    end;
  finally
    Source.Free;
  end;
end;

procedure TSQLParser_Test.NumericRoundingFunctions;
var Data : TDataItem;
begin
  Data:=TBISQL.From(Samples.Orders,
    'select distinct floor(2.4+OrderID*0), ceil(2.4+OrderID*0), '+
    'floor(-2.4+OrderID*0), ceiling(-2.4+OrderID*0)');
  try
    Data.Load(Data.AsTable);
    Assert.AreEqual<Int64>(1,Data.Count);
    Assert.AreEqual(2.0,Data[0].NumberAt(0),0.0);
    Assert.AreEqual(3.0,Data[1].NumberAt(0),0.0);
    Assert.AreEqual(-3.0,Data[2].NumberAt(0),0.0);
    Assert.AreEqual(-2.0,Data[3].NumberAt(0),0.0);
  finally
    Data.Free;
  end;
end;

procedure TSQLParser_Test.LogarithmBases;
var Data : TDataItem;
begin
  Data:=TBISQL.From(Samples.Orders,
    'select distinct ln(exp(1)+OrderID*0), log2(8+OrderID*0), log(100+OrderID*0)');
  try
    Assert.IsNotNull(Data);
    Data.Load(Data.AsTable);
    Assert.AreEqual<Int64>(1,Data.Count);
    Assert.AreEqual(1.0,Data[0].NumberAt(0),1E-6);
    Assert.AreEqual(3.0,Data[1].NumberAt(0),1E-6);
    Assert.AreEqual(2.0,Data[2].NumberAt(0),1E-6);
  finally
    Data.Free;
  end;
end;

procedure TSQLParser_Test.RejectsDuplicateSelectAlias;
begin
  Assert.WillRaiseWithMessageRegex(
    procedure
    var Data : TDataItem;
    begin
      Data:=TBISQL.From(Samples.Orders,'select OrderDate as O, OrderID as o where O > 0');
      Data.Free;
    end,
    ESQLParser,'.*Duplicate SELECT alias.*');
end;

procedure TSQLParser_Test.RejectsInvalidSortModifier;
begin
  Assert.WillRaise(
    procedure
    var Data : TDataItem;
    begin
      Data:=TBISQL.From(Samples.Demo,'select City from Customers sort by City desc unknown');
      Data.Free;
    end,
    ESQLParser);
end;

procedure TSQLParser_Test.RejectsMalformedSummarySort;
var Data : TDataItem;
    Query : TBIQuery;
begin
  Data:=TDataItem.Create(True);
  try
    Data.Items.Add('CLOSE',dkDouble);
    Data.Items.Add('DATETIME',dkDateTime);
    Query:=TBIQuery.Create(nil);
    try
      Query.Parse(Data,'count(CLOSE) group by Year(DATETIME) sort by CLOSE ascending, DATETIME ascending');
      Assert.AreEqual(2,Query.SortBy.Count);
      Assert.AreEqual('DATETIME',Query.SortBy[1].Data.Name);
      Assert.IsTrue(Query.SortBy[1].Ascending);

      Assert.WillRaiseWithMessageRegex(
        procedure
        begin
          Query.Parse(Data,'count(CLOSE) group by Year(DATETIME) sort by CLOSE ascendingDATETIME ascending');
        end,
        ESQLParser,'.*ascendingDATETIME.*');
    finally
      Query.Free;
    end;
  finally
    Data.Free;
  end;
end;

procedure TSQLParser_Test.SortsGroupedSummary(const Direction,FirstGroup,LastGroup:String;
  const FirstCount,LastCount:Integer);
var Input,GroupColumn,Data : TDataItem;
    Query : TBIQuery;
begin
  Input:=TDataItem.Create(True);
  try
    GroupColumn:=Input.Items.Add('Category',dkText);
    Input.Resize(4);
    GroupColumn.TextData[0]:='B';
    GroupColumn.TextData[1]:='C';
    GroupColumn.TextData[2]:='A';
    GroupColumn.TextData[3]:='A';

    Query:=TBIQuery.Create(nil);
    try
      Query.Parse(Input,'count(Category) group by Category sort by Category '+Direction);
      Data:=Query.Calculate;
      try
        Data.Load;
        Assert.AreEqual<Int64>(3,Data.Count);
        Assert.AreEqual(FirstGroup,Data['Category'].TextData[0]);
        Assert.AreEqual('B',Data['Category'].TextData[1]);
        Assert.AreEqual(LastGroup,Data['Category'].TextData[2]);
        Assert.AreEqual<Int64>(FirstCount,Data[1].Int64Data[0]);
        Assert.AreEqual<Int64>(1,Data[1].Int64Data[1]);
        Assert.AreEqual<Int64>(LastCount,Data[1].Int64Data[2]);
      finally
        Data.Free;
      end;
    finally
      Query.Free;
    end;
  finally
    Input.Free;
  end;
end;

procedure TSQLParser_Test.RejectsMalformedClause(const Clause:String);
begin
  Assert.WillRaise(
    procedure
    var Data : TDataItem;
    begin
      Data:=TBISQL.From(Samples.Demo,'select City from Customers '+Clause);
      Data.Free;
    end,
    ESQLParser);
end;

procedure TSQLParser_Test.NestedSelect;
var Expected, Actual : TDataItem;
begin
  Expected:=TBISQL.From(Samples.Demo,'select City as CustomerCity from Customers where Country = "France"');
  try
    Actual:=TBISQL.From(Samples.Demo,
      'select CustomerCity from (select City as CustomerCity from Customers where Country = "France")');
    try
      Assert.IsNotNull(Expected);
      Assert.IsNotNull(Actual);
      Expected.Load(Expected.AsTable);
      Actual.Load(Actual.AsTable);
      Assert.IsTrue(Expected.Count>0);
      Assert.IsTrue(TDataCompare.Same(Expected,Actual));
    finally
      Actual.Free;
    end;
  finally
    Expected.Free;
  end;
end;

procedure TSQLParser_Test.SummaryHaving;
var Data : TDataItem;
begin
  Data:=TBISQL.From(Samples.Demo,
    'select count(*) from Customers having {Count of Customers} > 100');
  try
    Assert.IsNotNull(Data);
    Data.Load(Data.AsTable);
    Assert.AreEqual<Int64>(0,Data.Count);
  finally
    Data.Free;
  end;
end;

procedure TSQLParser_Test.SummaryHavingUsesMeasureAlias;
var
  Data : TDataItem;
  Row : Integer;
begin
  Data:=TBISQL.From(Samples.Demo,
    'select Country, count(*) as Total from Customers group by Country having total > 10');
  try
    Assert.IsNotNull(Data);
    Data.Load(Data.AsTable);
    Assert.AreEqual<Int64>(3,Data.Count);
    Assert.AreEqual('Total',Data[1].Name);
    for Row:=0 to Data.Count-1 do
        Assert.IsTrue(Data[1].Int64Data[Row]>10);
  finally
    Data.Free;
  end;
end;

procedure TSQLParser_Test.StatisticalAggregates;
var Source, Data, Amount, LabelColumn : TDataItem;
begin
  Source:=TDataItem.Create(True);
  try
    Amount:=Source.Items.Add('Amount',TDataKind.dkInt32);
    LabelColumn:=Source.Items.Add('Label',TDataKind.dkText);
    Source.Resize(5);
    Amount.Int32Data[0]:=1;
    Amount.Int32Data[1]:=2;
    Amount.Int32Data[2]:=2;
    Amount.Int32Data[3]:=5;
    Amount.Missing[4]:=True;
    LabelColumn.TextData[0]:='a';
    LabelColumn.TextData[1]:='A';
    LabelColumn.TextData[2]:='a';
    LabelColumn.TextData[3]:='';
    LabelColumn.Missing[4]:=True;

    Data:=TBISQL.From(Source,
      'select CountDistinct(Label), Median(Amount), Percentile(Amount,75), StdDeviation(Amount)');
    try
      Assert.IsNotNull(Data);
      Data.Load(Data.AsTable);
      Assert.AreEqual<Int64>(1,Data.Count);
      Assert.AreEqual<Integer>(4,Data.Items.Count);
      Assert.AreEqual<Int64>(3,Data[0].Int64Data[0]);
      Assert.AreEqual(2.0,Data[1].DoubleData[0],1E-10);
      Assert.AreEqual(2.75,Data[2].DoubleData[0],1E-10);
      Assert.AreEqual(Sqrt(3),Data[3].DoubleData[0],1E-10);
    finally
      Data.Free;
    end;
  finally
    Source.Free;
  end;
end;

procedure TSQLParser_Test.GroupedPercentileRoundTrip;
var Source, Data : TDataItem;
    Summary : TSummary;
    SQL : String;
begin
  Source:=TDataItem.Create(True);
  try
    Source.Name:='Measurements';
    Source.Items.Add('Category',TDataKind.dkText);
    Source.Items.Add('Amount',TDataKind.dkInt32);
    Source.Append(['A',1]);
    Source.Append(['A',5]);
    Source.Append(['B',10]);
    Source.Append(['B',30]);

    Summary:=TSummary.Create(nil);
    try
      Summary.AddGroupBy(Source.Items[0]);
      Summary.AddMeasure(Source.Items[1],TAggregate.Percentile).Percentile:=25;
      SQL:=TBISQL.From(Summary);
    finally
      Summary.Free;
    end;

    Data:=TBISQL.From(Source,SQL);
    try
      Assert.IsNotNull(Data);
      Data.Load(Data.AsTable);
      Assert.AreEqual<Int64>(2,Data.Count);
      Assert.AreEqual('A',Data[0].TextData[0]);
      Assert.AreEqual(2.0,Data[1].DoubleData[0],1E-10);
      Assert.AreEqual('B',Data[0].TextData[1]);
      Assert.AreEqual(15.0,Data[1].DoubleData[1],1E-10);
    finally
      Data.Free;
    end;
  finally
    Source.Free;
  end;
end;

procedure TSQLParser_Test.Summary;
var Data : TDataItem;
    SQL : String;
    Sum : TSummary;

    tmp : TDataItem;
begin
  Sum:=Samples.CreateSummary(nil,7);
  try
    SQL:=TBISQL.From(Sum);
    Data:=TBISQL.From(Samples.Demo,SQL);
  finally
    Sum.Free;
  end;

  try
    Assert.IsNotNull(Data);

    Data.Load(Data.AsTable);

    Assert.AreEqual<Int64>(Data.Count,168);
    Assert.AreEqual(Data[0].Name,'Country');
    Assert.AreEqual<TDataKind>(Data[0].Kind,TDataKind.dkText);
    Assert.AreEqual<String>(Data[0].TextData[100],'Norway');

    Assert.AreEqual<Int64>(Data.Items.Count,3);
    Assert.AreEqual<Int64>(Data.Items[2].Count,168);
    Assert.AreEqual<Int64>(Data.Items[2].Items.Count,1);
    Assert.AreEqual(Data.Items[2].Items[0].Name,'CompanyName');

    Assert.AreEqual<Int64>(Data.Items[2].Items[0].Items.Count,29);

    tmp:=Data.Items[2].Items[0].Items[14];

    Assert.AreEqual(tmp.Name,'Ma Maison');
    Assert.AreEqual<TDataKind>(tmp.Kind,TDataKind.dkDouble);
    Assert.AreEqual<Int64>(tmp.Count,168);
    Assert.AreEqual<Double>(tmp.DoubleData[117],20);
  finally
    Data.Free;
  end;
end;

procedure TSQLParser_Test.TearDown;
begin
end;

procedure TSQLParser_Test.ScalarSubqueries;
var Data : TDataItem;
begin
  Data:=TBISQL.From(Samples.Demo,'select UnitPrice from Products where '+
       'UnitPrice >= (select max(UnitPrice) from Products) and '+
       'UnitPrice > (select min(UnitPrice) from Products)');
  try
    Data.Load(True);
    Assert.IsTrue(Data.Count>0);
  finally
    Data.Free;
  end;

  Assert.WillRaise(
    procedure
    var Invalid : TDataItem;
    begin
      Invalid:=TBISQL.From(Samples.Demo,'select UnitPrice from Products where '+
        'UnitPrice > (select UnitPrice from Products)');
      Invalid.Free;
    end,ESQLParser);
end;

procedure TSQLParser_Test.CompareNestedItems;
var A,B,X,Y : TDataItem;
    Diff : TDifference;
begin
  A:=TDataItem.Create;
  B:=TDataItem.Create;
  Diff:=nil;
  try
    X:=A.Items.Add('Group',TDataKind.dkUnknown).Items.Add('Value',TDataKind.dkInt32);
    Y:=B.Items.Add('Group',TDataKind.dkUnknown).Items.Add('Value',TDataKind.dkInt32);
    X.Resize(2);
    Y.Resize(2);
    X.Int32Data[1]:=42;
    Y.Int32Data[1]:=42;
    Assert.IsTrue(TDataCompare.Same(A,B));
    Y.Int32Data[1]:=43;
    Assert.IsFalse(TDataCompare.Same(A,B));
    Assert.IsFalse(TDataCompare.Same(A,B,Diff));
    Assert.IsNotEmpty(Diff.Reason);
    Assert.AreEqual(1,Diff.Items.Modified.Items.Count);
    X.Missing[1]:=True;
    Assert.IsFalse(TDataCompare.Same(A,B));
    Y.Missing[1]:=True;
    Assert.IsTrue(TDataCompare.Same(A,B));
    Y.Name:='Other';
    Assert.IsFalse(TDataCompare.Same(A,B));
    Y.Name:=X.Name;
    B.Items.Add('Extra',TDataKind.dkText);
    Assert.IsFalse(TDataCompare.Same(A,B,Diff));
    Assert.AreEqual(0,Diff.Items.Modified.Items.Count);
    Assert.AreEqual(1,Diff.Items.Added.Items.Count);
    Assert.AreEqual(2,B.Items.Count);
  finally
    Diff.Free;
    B.Free;
    A.Free;
  end;
end;

procedure TSQLParser_Test.ParseAll;
var Passed,Failed : Integer;
    Errors : String;
begin
  RunSQLRoundTrips(Passed,Failed,Errors);
  Assert.AreEqual(0,Failed,Errors);
  Assert.IsTrue(Passed>0);
end;

initialization
  TDUnitX.RegisterTestFixture(TSQLParser_Test);
end.
