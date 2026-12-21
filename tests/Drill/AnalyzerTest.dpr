program AnalyzerTest;
{$APPTYPE CONSOLE}

uses System.SysUtils, BI.Arrays, BI.Persist, BI.DataItem, BI.Expression,
     BI.Summary, BI.Analyzer;

procedure Check(OK:Boolean; const Text:string);
begin
  if not OK then raise Exception.Create(Text);
end;

procedure TestLanguage(A:TBIAnalyzer; const Lang,Qty,Price,Discount,YearName:string);
var T:TDataItem;
begin
  T:=TDataItem.Create(True);
  try
    T.Items.Add(Qty,dkInt32);
    T.Items.Add(Price,dkDouble);
    T.Items.Add(Discount,dkDouble);
    T.Items.Add(YearName,dkInt32);
    T.Resize(1);
    T.Items[2].DoubleData[0]:=0.15;
    Check(A.BestMeasure(T).Field=T.Items[0],Lang+' quantity');
    Check(A.Analyze(T.Items[1]).Aggregate=TAggregate.Average,Lang+' price');
    Check(A.Analyze(T.Items[2]).Aggregate=TAggregate.Average,Lang+' discount');
    Check(A.Analyze(T.Items[3]).Role=frDimension,Lang+' year');
    Check(A.SuggestedFormula(T)=Qty+' * '+Price+' * (1 - '+Discount+')',Lang+' formula');
    Writeln('OK  ',Lang);
  finally
    T.Free;
  end;
end;

procedure TestSample(A:TBIAnalyzer; const Sample,Table,Column:string; Role:TBIFieldRole);
var Root,Field:TDataItem;
    Path:string;
    Info:TBIFieldAnalysis;
begin
  Path:=ExpandFileName(ExtractFilePath(ParamStr(0))+'..\..\sampledata\'+Sample);
  Root:=TPersistence.Load(Path+'.bi');
  try
    TDataPersistence.Load(Path+'.databi',Root,False);
    Field:=Root.Items.Find(Table);
    if Field=nil then
    begin
      for Field in Root.Items.AsArray do Writeln(Field.Name);
      raise Exception.Create(Table);
    end;
    Field:=Field.Items.Find(Column);
    Check(Field<>nil,Sample+' missing '+Column);
    Info:=A.Analyze(Field);
    Writeln(Sample,'  ',Column,' -> ',Info.Reason);
    Check(Info.Role=Role,Sample+' '+Column);
  finally
    Root.Free;
  end;
end;

procedure TestCategories(A:TBIAnalyzer);
var T,Name,City,Region,Country:TDataItem;
    I:Integer;
begin
  T:=TDataItem.Create(True);
  try
    Name:=T.Items.Add('Name',dkText);
    Country:=T.Items.Add('Country',dkText);
    City:=T.Items.Add('City',dkText);
    Region:=T.Items.Add('Region',dkText);
    T.Resize(120);
    for I:=0 to 119 do
    begin
      Name.TextData[I]:='Customer '+IntToStr(I);
      Country.TextData[I]:='ES';
      City.TextData[I]:=IntToStr(I mod 40);
      Region.TextData[I]:=IntToStr(I mod 6);
    end;
    Check(A.Recommend(T,False).Axis=Region,'Group by repeated category');
    A.Dimension(Name);
    Check(A.BestDimension(T).Field=Name,'Manual dimension wins');
    A.Reset;
    A.Ignore(Region);
    Check(A.BestDimension(T).Field=City,'Ignore category');
  finally
    A.Reset;
    T.Free;
  end;
end;

procedure Run;
var DB,Lines,Products,Qty,Price,Extra,Code:TDataItem;
    A:TBIAnalyzer;
    FileName,Formula:string;
    I:Integer;

  procedure Expect(Field:TDataItem; Agg:TAggregate);
  var Info:TBIFieldAnalysis;
  begin
    Info:=A.Analyze(Field);
    Check(Info.HasAggregate and (Info.Aggregate=Agg),Field.Name);
    Writeln(Field.Name,' -> ',Agg.ToString,' (',Info.Reason,')');
  end;

begin
  FileName:=ExpandFileName(ExtractFilePath(ParamStr(0))+'..\..\sampledata\SQLite_Demo.bi');
  DB:=TPersistence.Load(FileName);
  A:=TBIAnalyzer.Create;
  Extra:=TDataItem.Create(True);
  try
    TDataPersistence.Load(ChangeFileExt(FileName,'.databi'),DB,False);
    Lines:=DB['"Order Details"'];
    Products:=DB['Products'];
    Qty:=Lines['Quantity'];
    Price:=Lines['UnitPrice'];
    Expect(Qty,TAggregate.Sum);
    Expect(Price,TAggregate.Average);
    Expect(Lines['Discount'],TAggregate.Average);
    Expect(Products['ProductID'],TAggregate.CountDistinct);
    Expect(Products['UnitsInStock'],TAggregate.Sum);
    Check(A.Analyze(Products['CategoryID']).Role=frRelation,'CategoryID');
    Check(A.Analyze(Products['ProductName']).Role=frDimension,'ProductName');
    Check(A.Analyze(DB['Orders']['OrderDate']).DatePart=TDateTimePart.Year,'OrderDate');
    Check(A.BestMeasure(Lines).Field=Qty,'best measure');
    Formula:=A.SuggestedFormula(Lines);
    Writeln(Formula);
    Check(Formula='Quantity * UnitPrice * (1 - Discount)','formula');
    A.Measure(Price,TAggregate.Maximum);
    Check(A.BestMeasure(Lines).Field=Price,'override');
    A.Ignore(Qty);
    Check(A.SuggestedFormula(Lines)='','ignored');
    A.Dimension(Price);
    Check(not A.Analyze(Price).HasAggregate,'dimension');
    A.Reset;
    Check(A.BestMeasure(Lines).Field=Qty,'reset');
    Code:=Extra.Items.Add('Segment',dkInt32);
    Extra.Items.Add('Year(OrderDate)',dkInt32);
    Extra.Items.Add('Amount',dkDouble).Additivity:=daNonAdditive;
    Extra.Resize(100);
    for I:=0 to 99 do Code.Int32Data[I]:=I mod 4;
    Check(A.Analyze(Code).Role=frDimension,'cardinality');
    Check(A.Analyze(Extra.Items[1]).Role=frDimension,'year');
    Check(not A.Analyze(Extra.Items[2]).HasAggregate,'non-additive');
    Extra.Items[2].Additivity:=daAdditive;
    Expect(Extra.Items[2],TAggregate.Sum);
    Extra.Clear;
    Extra.AsTable:=True;
    Extra.Items.Add('Quantity',dkInt32);
    Extra.Items.Add('UnitPrice',dkDouble);
    Extra.Items.Add('Discount',dkDouble);
    Extra.Resize(1);
    Extra.Items[2].DoubleData[0]:=15;
    Check(A.SuggestedFormula(Extra)='','discount outside fractional range');
    TestCategories(A);
    TestLanguage(A,'CA','Quantitat','Preu_Unitari','Descompte','Any');
    TestLanguage(A,'ES','Cantidad','PrecioUnitario','Descuento','AÑO');
    TestLanguage(A,'FR','QUANTITÉ','PrixUnitaire','Remise','Année');
    TestLanguage(A,'IT','Quantità','PrezzoUnitario','Sconto','Anno');
    TestLanguage(A,'PT','Quantidade','PreçoUnitário','Desconto','Ano');
    TestLanguage(A,'DE','Menge','Stückpreis','Rabatt','Jahr');
    TestSample(A,'DBDemos','customer','TaxRate',frMeasure);
    TestSample(A,'TechProducts','Fact_Invoices','Invoice_Value',frMeasure);
    TestSample(A,'TechProducts','Fact_Invoices','Invoice_year',frDimension);
    TestSample(A,'Restaurants','restaurants','cuisine',frDimension);
    Writeln('OK');
  finally
    Extra.Free;
    A.Free;
    DB.Free;
  end;
end;

begin
  try
    Run;
  except
    on E:Exception do begin Writeln('ERROR ',E.Message); ExitCode:=1; end;
  end;
  if ParamStr(1)<>'--batch' then Readln;
end.

