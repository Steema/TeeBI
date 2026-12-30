unit BI.Analyzer;

interface

uses BI.Drill, BI.Query, BI.DataItem, BI.Summary, BI.Expression;

type
  {$SCOPEDENUMS ON}
  TBIVisualStyle=(Bars,Lines,Areas,StackedBars,PercentBars,StackedAreas,Surface,Tower,Automatic,HorizontalBars,Points,Pie,Donut);
  {$SCOPEDENUMS OFF}
  TBIVisualStyles=set of TBIVisualStyle;

  TBIVisual=record
    Axis,Series,Measure:TDataItem;
    Aggregate:TAggregate;
    ByYear:Boolean;
    Style:TBIVisualStyle;
    Available:TBIVisualStyles;
  end;

  TBIFieldRole=(frIgnored,frKey,frRelation,frDimension,frTime,frMeasure,frUncertain);

  TBIFieldAnalysis=record
    Field:TDataItem;
    Role:TBIFieldRole;
    HasAggregate:Boolean;
    Aggregate:TAggregate;
    DatePart:TDateTimePart;
    Priority:Integer;
    Reason:string;
  end;

  TBIMeasureChoice=record
    Fact,Field,UnitPrice,Discount:TDataItem;
    Aggregate:TAggregate;
    Formula:string;
    function Caption:string;
    procedure Apply(const Query:TBIQuery);
  end;

  // Per-session preferences. Source items are borrowed and must outlive the analyzer.
  TBIAnalyzer=class
  private
    FOverrides:TArray<TBIFieldAnalysis>;
    function LineFormula(const Table:TDataItem; out Qty,Price,Discount:TDataItem):string;
    procedure SetOverride(const Field:TDataItem; Role:TBIFieldRole; Agg:TAggregate);
  public
    procedure Measure(const Field:TDataItem; Agg:TAggregate);
    procedure Dimension(const Field:TDataItem);
    procedure Ignore(const Field:TDataItem);
    procedure Reset;
    function Analyze(const Field:TDataItem):TBIFieldAnalysis;
    function Tables(const Source:TDataItem; out Preferred:TDataItem):TDataArray;
    function Recommend(const Table:TDataItem; const AutoSeries:Boolean=True):TBIVisual;
    class function Geometry(const Table:TDataItem):TDataItem; static;
    class function FormsGrid(const X,Y:TDataItem):Boolean; static;
    class function Visual(const Axis,Series,Measure:TDataItem; const Agg:TAggregate;
                          const ByYear:Boolean):TBIVisual; static;
    function BestDimension(const Table:TDataItem):TBIFieldAnalysis;
    function Dimensions(const Table:TDataItem):TDataArray;
    function SeriesFields(const Fact,Axis:TDataItem; out Suggested:TDataItem):TDataArray;
    function Measures(const Table:TDataItem; const DimensionField:TDataItem=nil):TArray<TBIMeasureChoice>;
    // Caller owns the session. Source tables must outlive it.
    function CreateDrill(const DimensionField:TDataItem; const Choice:TBIMeasureChoice; const Series:TDataItem=nil):TBIDrill; overload;
    function CreateDrill(const Table:TDataItem; AutoSeries:Boolean=False):TBIDrill; overload;
    function BestMeasure(const Table:TDataItem):TBIFieldAnalysis;
    function SuggestedFormula(const Table:TDataItem):string;
  end;

implementation

uses BI.Expressions, System.SysUtils, System.StrUtils, BI.Arrays;

type TFieldAccess=class(TDataItem);

class function TBIAnalyzer.Geometry(const Table:TDataItem):TDataItem;
var G,K:TDataItem;
    I:TInteger;
begin
  result:=nil;
  if (Table=nil) or not Table.AsTable then Exit;
  G:=Table.Items.Find('Geometry');
  if (G=nil) or (G.Kind<>dkText) then Exit;
  K:=Table.Items.Find('GeometryType');
  if (K=nil) or (K.Kind<>dkText) or (G.Count<>K.Count) then Exit;
  G.Load;
  K.Load;
  if (Length(G.TextData)<G.Count) or (Length(K.TextData)<K.Count) then Exit;
  for I:=0 to G.Count-1 do
    if not G.Missing[I] and not K.Missing[I] and
       (IndexText(K.TextData[I],['Point','MultiPoint','LineString','MultiLineString',
                                 'Polygon','MultiPolygon','GeometryCollection'])>=0) then
      Exit(G);
end;

class function TBIAnalyzer.FormsGrid(const X,Y:TDataItem):Boolean;
var Row,XBin,YBin,Cell : TNativeInteger;
    Width,Height : TInteger;
    Seen : array of Boolean;
begin
  result:=False;
  if (X=nil) or (Y=nil) or (X.Count<>Y.Count) then Exit;

  X.Stats;
  Y.Stats;
  if (X.DataMap=nil) or (Y.DataMap=nil) then
     Exit;

  Width:=X.DataMap.Count;
  Height:=Y.DataMap.Count;
  if (Width<2) or (Height<2) or (X.Count mod Width<>0) or (X.Count div Width<>Height) then
     Exit;

  SetLength(Seen,X.Count);
  for Row:=0 to X.Count-1 do
  begin
    if X.Missing[Row] or Y.Missing[Row] or
       not X.FindInMap(Row,XBin) or not Y.FindInMap(Row,YBin) then
       Exit;

    Cell:=YBin*Width+XBin;
    if Seen[Cell] then
       Exit;

    Seen[Cell]:=True;
  end;
  result:=True;
end;

function Normal(const S:string):string;
const Accents='àáâäèéêëìíîïòóôöùúûüçñãõ';
      Plain  ='aaaaeeeeiiiioooouuuucnao';
var I,P,N:Integer;
    C:Char;
begin
  result:=S.ToLowerInvariant;
  N:=0;
  for I:=1 to Length(result) do
  begin
    C:=result[I];
    if CharInSet(C,[' ','_','-']) then Continue;
    P:=Pos(C,Accents);
    Inc(N);
    if P>0 then result[N]:=Plain[P] else result[N]:=C;
  end;
  SetLength(result,N);
  if MatchText(result,['qty','quantitat','cantidad','quantite','quantita','quantidade','menge']) then
     result:='quantity'
  else if MatchText(result,['preuunitari','preciounitario','prixunitaire','prezzounitario',
                            'precounitario','stuckpreis','einzelpreis']) then result:='unitprice'
  else if MatchText(result,['descompte','descuento','remise','sconto','desconto','rabatt']) then result:='discount'
  else if MatchText(result,['preu','precio','prix','prezzo','preco','preis']) then result:='price'
  else if MatchText(result,['vendes','ventas','ventes','vendite','vendas','umsatz']) then result:='sales'
  else if MatchText(result,['import','importe','montant','importo','valor','betrag']) then result:='amount'
  else if MatchText(result,['any','ano','annee','anno','jahr','invoiceyear']) then result:='year'
  else if MatchText(result,['mes','mois','mese','monat']) then result:='month'
  else if MatchText(result,['trimestre','quartal']) then result:='quarter'
  else if MatchText(result,['dia','jour','giorno','tag']) then result:='day'
  else if MatchText(result,['codipostal','codigopostal','codepostal','postleitzahl','zip']) then result:='postalcode'
  else if MatchText(result,['percentatge','porcentaje','pourcentage','percentuale','porcentagem','prozent']) then result:='percent';
end;
procedure TBIAnalyzer.SetOverride(const Field:TDataItem; Role:TBIFieldRole; Agg:TAggregate);
var I:Integer;
begin
  if Field=nil then raise EArgumentNilException.Create('Field');
  I:=0;
  while (I<Length(FOverrides)) and (FOverrides[I].Field<>Field) do Inc(I);
  if I=Length(FOverrides) then SetLength(FOverrides,I+1);
  FOverrides[I].Field:=Field;
  FOverrides[I].Role:=Role;
  FOverrides[I].HasAggregate:=Role=frMeasure;
  FOverrides[I].Aggregate:=Agg;
  FOverrides[I].Priority:=100;
  FOverrides[I].Reason:='Manual';
end;

procedure TBIAnalyzer.Measure(const Field:TDataItem; Agg:TAggregate);
begin
  SetOverride(Field,frMeasure,Agg);
end;

procedure TBIAnalyzer.Dimension(const Field:TDataItem);
begin
  SetOverride(Field,frDimension,TAggregate.Count);
end;

procedure TBIAnalyzer.Ignore(const Field:TDataItem);
begin
  SetOverride(Field,frIgnored,TAggregate.Count);
end;

procedure TBIAnalyzer.Reset;
begin
  FOverrides:=nil;
end;

function TBIAnalyzer.Analyze(const Field:TDataItem):TBIFieldAnalysis;
var Entry:TBIFieldAnalysis;
    Name:string;

  procedure SetRole(Role:TBIFieldRole; Priority:Integer; const Reason:string);
  begin
    result.Role:=Role;
    result.Priority:=Priority;
    result.Reason:=Reason;
  end;

  procedure Suggest(Agg:TAggregate; Priority:Integer; const Reason:string);
  begin
    SetRole(frMeasure,Priority,Reason);
    result.HasAggregate:=True;
    result.Aggregate:=Agg;
  end;

begin
  result:=Default(TBIFieldAnalysis);
  if Field=nil then Exit;
  for Entry in FOverrides do
      if Entry.Field=Field then Exit(Entry);
  result.Field:=Field;
  if Field.AsTable or (Field.Kind=dkUnknown) then Exit;

  Name:=Normal(Field.Name);
  if (Name='geometry') and (Geometry(Field.Parent)=Field) then Exit;
  if Field.Primary or TFieldAccess(Field).HasMaster or
     (Name='id') or EndsStr('ID',Field.Name) or EndsStr('Id',Field.Name) or
     EndsText('_id',Field.Name) then
  begin
    if TFieldAccess(Field).HasMaster then SetRole(frRelation,80,'Master')
    else SetRole(frKey,70,'Identifier');
    result.HasAggregate:=True;
    result.Aggregate:=TAggregate.CountDistinct;
  end
  else if Field.Kind=dkDateTime then
  begin
    SetRole(frTime,90,'Date');
    result.DatePart:=TDateTimePart.Year;
  end
  else if not Field.Kind.IsNumeric then
    SetRole(frDimension,70,'Categorical')
  else if MatchText(Name,['longitude','latitude','longitud','latitud']) then
    SetRole(frDimension,75,'Coordinate')
  else if MatchText(Name,['elevation','altitude','altitud']) then
    Suggest(TAggregate.Average,80,'Height')
  else if Field.Additivity=daAdditive then
    Suggest(TAggregate.Sum,95,'Additive')
  else if MatchText(Name,['year','month','quarter','day',
                          'postalcode','zipcode','code']) or StartsText('year(',Name) or StartsText('any(',Name) or
                          StartsText('ano(',Name) or StartsText('annee(',Name) then
    SetRole(frDimension,85,'Calendar or code')
  else if MatchText(Name,['unitprice','price','discount','rate','percent','percentage',
                          'taxrate','ratio','discountpct','unitpricediscountpct']) or EndsStr('%',Name) then
    Suggest(TAggregate.Average,70,'Unit price or rate')
  else if Field.Additivity=daNonAdditive then
    SetRole(frUncertain,0,'Non-additive')
  else if MatchText(Name,['salesamount','orderquantity','extendedamount','discountamount',
                          'totalproductcost','taxamt','quantity','unitsinstock','unitsonorder','sales','amount',
                          'revenue','nights','overnightstays','pernoctacions','pernoctaciones','freight','invoicevalue','shippingcost']) then
    Suggest(TAggregate.Sum,90,'Quantity or amount')
  else if Field.Kind in [dkInt32,dkInt64] then
  begin
    Field.Load;
    Field.Stats;
    if (Field.DataMap<>nil) and (Field.DataMap.Count>1) and
       (Field.DataMap.Count<=Field.Count div 10) then
       SetRole(frDimension,40,'Repeated integer')
    else SetRole(frUncertain,0,'Ambiguous integer');
  end
  else SetRole(frUncertain,0,'Unknown aggregation');
end;

function TBIAnalyzer.Dimensions(const Table:TDataItem):TDataArray;
var Source,Field:TDataItem;
begin
  result:=nil;
  // Follow resolved masters across containers. Visit each unambiguous table once.
  for Source in TBIDrill.UniqueTables(Table) do
    for Field in Source.Items.AsArray do
      if Analyze(Field).Role in [frDimension,frTime] then result.Add(Field);
end;

function TBIMeasureChoice.Caption:string;
var S:string;
begin
  S:=Fact.Name;
  if Formula<>'' then S:=S+'.('+Formula+')'
  else if Field<>Fact then S:=S+'.'+Field.Name;
  result:=Aggregate.ToString+'('+S+')';
end;

procedure TBIMeasureChoice.Apply(const Query:TBIQuery);
var Expr:TExpression;
begin
  if UnitPrice=nil then Query.Measures.Add(Field,Aggregate)
  else
  begin
    // Bind fields directly, including translated names containing spaces.
    Expr:=TArithmeticExpression.Create(TDataItemExpression.Create(Field),
      TArithmeticOperand.Multiply,TDataItemExpression.Create(UnitPrice));
    if Discount<>nil then
      Expr:=TArithmeticExpression.Create(Expr,TArithmeticOperand.Multiply,
        TArithmeticExpression.Create(TIntegerExpression.Create(1),
          TArithmeticOperand.Subtract,TDataItemExpression.Create(Discount)));
    Query.Measures.Add(Field,Aggregate).Expression:=Expr;
  end;
end;

function TBIAnalyzer.Measures(const Table,DimensionField:TDataItem):TArray<TBIMeasureChoice>;
var Choices:TArray<TBIMeasureChoice>;

  procedure Collect(const Fact:TDataItem);
  var F,Qty,Price,Discount:TDataItem;
      Info:TBIFieldAnalysis;
      Formula:string;

    procedure Add(const Field:TDataItem; Agg:TAggregate; const Expression:string='';
                  const UnitPrice:TDataItem=nil; const Rate:TDataItem=nil);
    var N:Integer;
    begin
      N:=Length(Choices);
      SetLength(Choices,N+1);
      Choices[N].Fact:=Fact;
      Choices[N].Field:=Field;
      Choices[N].Aggregate:=Agg;
      Choices[N].Formula:=Expression;
      Choices[N].UnitPrice:=UnitPrice;
      Choices[N].Discount:=Rate;
    end;

  begin
    Add(Fact,TAggregate.Count);
    for F in Fact.Items.AsArray do
    begin
      Info:=Analyze(F);
      if Info.HasAggregate then Add(F,Info.Aggregate);
    end;
    Formula:=LineFormula(Fact,Qty,Price,Discount);
    if Formula<>'' then
    begin
      if Discount<>nil then Add(Qty,TAggregate.Sum,Qty.Name+' * '+Price.Name,Price);
      Add(Qty,TAggregate.Sum,Formula,Price,Discount);
    end;
  end;

var Fact:TDataItem;
begin
  Choices:=nil;
  for Fact in TBIDrill.DetailTables(Table,DimensionField) do Collect(Fact);
  result:=Choices;
end;

function TBIAnalyzer.SeriesFields(const Fact,Axis:TDataItem; out Suggested:TDataItem):TDataArray;
const MaxSeries=12;
var Field:TDataItem;
    N,Best:Integer;

  // An automatic split must not silently discard unmatched facts.
  function Complete(const Master:TDataItem):Boolean;
  var Path:TDataHops;
      I:TInteger;
  begin
    Path:=TDataHops.Create;
    try
      Path.Main:=Fact;
      Path.Add(Master);
      Path.Init;
      if not Path.Valid then Exit(False);
      for I:=0 to Fact.Count-1 do
      begin
        Path.Invalidate(I);
        if Path.Hops[0].Index<0 then Exit(False);
      end;
      result:=True;
    finally
      Path.Free;
    end;
  end;

begin
  result:=nil;
  Suggested:=nil;
  Best:=7;
  for Field in Dimensions(Fact) do
  begin
    if (Field=Axis) or (Field.Kind=dkDateTime) then Continue;
    Field.Load;
    Field.Stats;
    if Field.DataMap=nil then Continue;
    N:=Field.DataMap.Count;
    if Axis.Kind.IsNumeric and Field.Kind.IsNumeric and (Axis.Parent=Fact) and
       (Field.Parent=Fact) and (Suggested=nil) and (Fact.Count<=65536) and
       TBIAnalyzer.FormsGrid(Axis,Field) then
    begin
      Suggested:=Field;
      result.Add(Field);
      Continue;
    end;
    if (N<2) or (N>MaxSeries) then Continue;
    result.Add(Field);
    // For a timeline prefer the first descriptive label of a small lookup.
    if (Axis.Kind=dkDateTime) and (Field.Parent<>Fact) and (Field.Kind=dkText) and
       (Field.Count=N) and (N<Best) and (Field.Missing.Count=0) and Complete(Field.Parent) then
    begin
      Suggested:=Field;
      Best:=N;
    end;
  end;
end;

function TBIAnalyzer.CreateDrill(const DimensionField:TDataItem;
  const Choice:TBIMeasureChoice; const Series:TDataItem):TBIDrill;
var Q:TBIQuery;
begin
  Q:=TBIQuery.Create(nil);
  try
    Q.Dimensions.Add(DimensionField);
    if DimensionField.Kind=dkDateTime then
      Q.Dimensions[0].DatePart:=Analyze(DimensionField).DatePart;
    if Series<>nil then
    begin
      Q.Dimensions[0].Style:=TDimensionStyle.Row;
      Q.Dimensions.Add(Series,TDimensionStyle.Row);
    end;
    Choice.Apply(Q);
    Q.RemoveMissing.Rows:=True;
    result:=TBIDrill.Create(Q,Series);
  finally
    Q.Free;
  end;
end;

function TBIAnalyzer.BestDimension(const Table:TDataItem):TBIFieldAnalysis;
var Field:TDataItem;
    Info:TBIFieldAnalysis;
    BestRank:Integer;

  // Break ties only on local text fields. Lookup labels can be unique
  // in their own table yet group many rows in the fact table.
  function CategoryRank(const Column:TDataItem):Integer;
  const MaxGroups=24;
  var N,Present:TInteger;
  begin
    result:=0;
    if (Column.Parent<>Table) or (Column.Kind<>dkText) then Exit;
    Column.Load;
    Column.Stats;
    if Column.DataMap=nil then Exit;
    N:=Column.DataMap.Count;
    Present:=Column.Count-Column.Missing.Count;
    if (N<2) or (N>Present div 2) or (Present<Column.Missing.Count) then Exit;
    result:=1+Ord(N<=MaxGroups);
  end;

begin
  result:=Default(TBIFieldAnalysis);
  BestRank:=-1;
  for Field in Dimensions(Table) do
  begin
    Info:=Analyze(Field);
    if Info.Priority>result.Priority then
    begin
      result:=Info;
      BestRank:=-1;
    end
    else if (Info.Priority=result.Priority) and (Info.Priority<100) and
            (Field.Kind=dkText) and (result.Field.Kind=dkText) and
            (Field.Parent=Table) and (result.Field.Parent=Table) then
    begin
      if BestRank<0 then BestRank:=CategoryRank(result.Field);
      if (BestRank<2) and (CategoryRank(Field)>BestRank) then
      begin
        result:=Info;
        BestRank:=-1;
      end;
    end;
  end;
end;

function TBIAnalyzer.Tables(const Source:TDataItem; out Preferred:TDataItem):TDataArray;
var Candidates:TDataArray;
    BestScore:Integer;

  procedure Visit(const Node:TDataItem);
  var Child:TDataItem;
      DimensionInfo,MeasureInfo:TBIFieldAnalysis;
      Score:Integer;
  begin
    if Node=nil then Exit;
    if not Node.AsTable then
    begin
      if Node.Kind=dkUnknown then
        for Child in Node.Items.AsArray do Visit(Child);
      Exit;
    end;

    if Node.Count=0 then Exit;
    DimensionInfo:=BestDimension(Node);
    if DimensionInfo.Field=nil then Exit;
    Candidates.Add(Node);
    // Prefer a reliable local measure, then a local dimension. Preserve
    // declaration order on ties. Count-only tables remain selectable.
    MeasureInfo:=BestMeasure(Node);
    Score:=2*MeasureInfo.Priority+Ord(DimensionInfo.Field.Parent=Node);
    if Score>BestScore then
    begin
      BestScore:=Score;
      Preferred:=Node;
    end;
  end;

begin
  Preferred:=nil;
  BestScore:=-1;
  Visit(Source);
  result:=Candidates;
end;

class function TBIAnalyzer.Visual(const Axis,Series,Measure:TDataItem; const Agg:TAggregate;
                                  const ByYear:Boolean):TBIVisual;

  function LongTimeline:Boolean;
  const Threshold=8;
  var Years:array[0..Threshold-1] of Word;
      Year,Month,Day:Word;
      I,J,N:Integer;
  begin
    Axis.Load;
    N:=0;
    for I:=0 to Axis.Count-1 do
      if not Axis.Missing[I] then
      begin
        DecodeDate(Axis.DateTimeData[I],Year,Month,Day);
        J:=0;
        while (J<N) and (Years[J]<>Year) do Inc(J);
        if J=N then
        begin
          Years[N]:=Year;
          Inc(N);
          if N=Threshold then Exit(True);
        end;
      end;
    result:=False;
  end;

begin
  result.Axis:=Axis;
  result.Series:=Series;
  result.Measure:=Measure;
  result.Aggregate:=Agg;
  result.ByYear:=ByYear and (Axis.Kind=dkDateTime);
  result.Style:=TBIVisualStyle.Bars;
  result.Available:=[TBIVisualStyle.Bars..TBIVisualStyle.Areas];
  if result.ByYear and LongTimeline then result.Style:=TBIVisualStyle.Lines;
  if Series=nil then Exit;

  if (Agg in [TAggregate.Sum,TAggregate.Count]) and (Measure.Additivity<>daNonAdditive) then
    result.Available:=result.Available+[TBIVisualStyle.StackedBars..TBIVisualStyle.StackedAreas];
  if Axis.Kind.IsNumeric and Series.Kind.IsNumeric and (Axis.Parent=Series.Parent) and
     TBIAnalyzer.FormsGrid(Axis,Series) then
  begin
    result.Available:=result.Available+[TBIVisualStyle.Surface,TBIVisualStyle.Tower];
    result.Style:=TBIVisualStyle.Surface;
  end;
end;

function TBIAnalyzer.Recommend(const Table:TDataItem; const AutoSeries:Boolean):TBIVisual;
var Axis,Info:TBIFieldAnalysis;
    Split:TDataItem;
begin
  Axis:=BestDimension(Table);
  if Axis.Field=nil then Exit(Default(TBIVisual));
  Info:=BestMeasure(Table);
  if Info.Field=nil then
  begin
    Info.Field:=Table;
    Info.Aggregate:=TAggregate.Count;
  end;
  Split:=nil;
  if AutoSeries then SeriesFields(Table,Axis.Field,Split);
  result:=Visual(Axis.Field,Split,Info.Field,Info.Aggregate,Axis.DatePart=TDateTimePart.Year);
end;

function TBIAnalyzer.CreateDrill(const Table:TDataItem; AutoSeries:Boolean):TBIDrill;
var Plan:TBIVisual;
    Choice:TBIMeasureChoice;
begin
  Plan:=Recommend(Table,AutoSeries);
  if Plan.Axis=nil then Exit(nil);
  Choice:=Default(TBIMeasureChoice);
  Choice.Fact:=Table;
  Choice.Field:=Plan.Measure;
  Choice.Aggregate:=Plan.Aggregate;
  result:=CreateDrill(Plan.Axis,Choice,Plan.Series);
end;

function TBIAnalyzer.BestMeasure(const Table:TDataItem):TBIFieldAnalysis;
var Field:TDataItem;
    Entry:TBIFieldAnalysis;
begin
  result:=Default(TBIFieldAnalysis);
  for Field in Table.Items.AsArray do
  begin
    Entry:=Analyze(Field);
    if (Entry.Role=frMeasure) and (Entry.Priority>result.Priority) then result:=Entry;
  end;
end;

function TBIAnalyzer.SuggestedFormula(const Table:TDataItem):string;
var Qty,Price,Discount:TDataItem;
begin
  result:=LineFormula(Table,Qty,Price,Discount);
end;

function TBIAnalyzer.LineFormula(const Table:TDataItem; out Qty,Price,Discount:TDataItem):string;
var I:Integer;
begin
  result:='';
  Qty:=nil;
  Price:=nil;
  Discount:=nil;
  for I:=0 to Table.Items.Count-1 do
  begin
    case IndexText(Normal(Table.Items[I].Name),['quantity','unitprice','discount']) of
      0: if Qty=nil then Qty:=Table.Items[I] else Exit;
      1: if Price=nil then Price:=Table.Items[I] else Exit;
      2: if Discount=nil then Discount:=Table.Items[I] else Exit;
    end;
  end;
  if (Analyze(Qty).Role<>frMeasure) or (Analyze(Price).Role<>frMeasure) or
     not Qty.Kind.IsNumeric or not Price.Kind.IsNumeric then Exit;
  if Discount=nil then Exit(Qty.Name+' * '+Price.Name);
  if (Analyze(Discount).Role<>frMeasure) or not Discount.Kind.IsNumeric then Exit;
  Discount.Load;
  if Discount.Count=0 then Exit;
  for I:=0 to Discount.Count-1 do
      if Discount.Missing[I] or (Discount.NumberAt(I)<0) or (Discount.NumberAt(I)>1) then Exit;
  result:=Qty.Name+' * '+Price.Name+' * (1 - '+Discount.Name+')';
end;

end.

