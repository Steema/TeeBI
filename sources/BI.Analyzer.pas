unit BI.Analyzer;

interface

uses BI.Query, BI.DataItem, BI.Summary, BI.Expression;

type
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
    function Dimensions(const Table:TDataItem):TDataArray;
    function Measures(const Table:TDataItem; const DimensionField:TDataItem=nil):TArray<TBIMeasureChoice>;
    function BestMeasure(const Table:TDataItem):TBIFieldAnalysis;
    function SuggestedFormula(const Table:TDataItem):string;
  end;

implementation

uses BI.Drill, BI.Expressions, System.SysUtils, System.StrUtils, BI.Arrays;

type TFieldAccess=class(TDataItem);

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
  else if Field.Additivity=daAdditive then
    Suggest(TAggregate.Sum,95,'Additive')
  else if MatchText(Name,['year','month','quarter','day',
                          'postalcode','zipcode','code']) or StartsText('year(',Name) or StartsText('any(',Name) or
                          StartsText('ano(',Name) or StartsText('annee(',Name) then
    SetRole(frDimension,85,'Calendar or code')
  else if MatchText(Name,['unitprice','price','discount','rate','percent','percentage',
                          'taxrate','ratio']) or EndsStr('%',Name) then
    Suggest(TAggregate.Average,70,'Unit price or rate')
  else if Field.Additivity=daNonAdditive then
    SetRole(frUncertain,0,'Non-additive')
  else if MatchText(Name,['quantity','unitsinstock','unitsonorder','sales','amount',
                          'revenue','freight','invoicevalue','shippingcost']) then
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

