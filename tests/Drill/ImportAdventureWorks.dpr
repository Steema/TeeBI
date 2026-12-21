program ImportAdventureWorks;
{$APPTYPE CONSOLE}

// Microsoft AdventureWorksDW sales sample. Run from tests/Drill with the
// official zip as argument. No SQL scripts are executed.
// https://github.com/Microsoft/sql-server-samples/releases/download/adventureworks/AdventureWorksDW-data-warehouse-install-script.zip
uses System.SysUtils, System.Classes, System.Zip, BI.Arrays, BI.DataItem, BI.Persist;

procedure Run;
var DB:TDataItem;
    Zip:TZipFile;
    FS:TFormatSettings;

  // Each descriptor selects a zero-based CSV column, data type and original name.
  // A fourth token identifies the dimension whose first column is the master.
  procedure Import(const Name:string; const Fields:array of string);
  var T,F:TDataItem;
      Bytes:TBytes;
      Lines,Parts,Spec:TArray<string>;
      Indices:TArray<Integer>;
      I,J,N:Integer;
      V:string;
      Kind:TDataKind;
  begin
    Zip.Read(Name+'.csv',Bytes);
    Lines:=TEncoding.UTF8.GetString(Bytes).Split([#10],TStringSplitOptions.ExcludeEmpty);
    T:=TDataItem.Create(True);
    DB.Items.Add(T);
    T.Name:=Name;
    SetLength(Indices,Length(Fields));
    for J:=0 to High(Fields) do
    begin
      Spec:=Fields[J].Split([' ']);
      Indices[J]:=StrToInt(Spec[0]);
      case Spec[1][1] of
        'I': Kind:=dkInt32;
        'D': Kind:=dkDateTime;
        'F': Kind:=dkDouble;
        'S': Kind:=dkText;
      else raise Exception.Create(Fields[J]);
      end;
      F:=T.Items.Add(Spec[2],Kind);
      F.Primary:=(J=0) and Name.StartsWith('Dim');
      if Length(Spec)>3 then F.Master:=DB[Spec[3]].Items[0];
    end;
    T.Resize(Length(Lines));
    for I:=0 to High(Lines) do
    begin
      Parts:=Lines[I].Split(['|']);
      for J:=0 to High(Indices) do
      begin
        N:=Indices[J];
        if N>High(Parts) then raise Exception.CreateFmt('%s row %d',[Name,I]);
        V:=Parts[N].Trim;
        F:=T.Items[J];
        if V='' then F.Missing[I]:=True
        else case F.Kind of
          dkInt32: F.Int32Data[I]:=StrToInt(V);
          dkDouble: F.DoubleData[I]:=StrToFloat(V,FS);
          dkText: F.TextData[I]:=V;
          dkDateTime: F.DateTimeData[I]:=EncodeDate(StrToInt(Copy(V,1,4)),
                      StrToInt(Copy(V,6,2)),StrToInt(Copy(V,9,2)));
        end;
      end;
    end;
    Writeln(Name,' ',T.Count);
  end;

begin
  FS:=TFormatSettings.Invariant;
  Zip:=TZipFile.Create;
  DB:=TDataItem.Create(False);
  try
    Zip.Open(ParamStr(1),zmRead);
    DB.Name:='AdventureWorksDW';
    Import('DimProductCategory',['0 I ProductCategoryKey','2 S EnglishProductCategoryName']);
    Import('DimProductSubcategory',['0 I ProductSubcategoryKey','2 S EnglishProductSubcategoryName',
      '5 I ProductCategoryKey DimProductCategory']);
    Import('DimProduct',['0 I ProductKey','2 I ProductSubcategoryKey DimProductSubcategory',
      '5 S EnglishProductName','10 S Color','14 S Size','18 S ProductLine','22 S ModelName']);
    Import('DimSalesTerritory',['0 I SalesTerritoryKey','2 S SalesTerritoryRegion',
      '3 S SalesTerritoryCountry','4 S SalesTerritoryGroup']);
    Import('DimCurrency',['0 I CurrencyKey','1 S CurrencyAlternateKey','2 S CurrencyName']);
    Import('DimPromotion',['0 I PromotionKey','2 S EnglishPromotionName','5 F DiscountPct',
      '6 S EnglishPromotionType','9 S EnglishPromotionCategory']);
    Import('DimGeography',['0 I GeographyKey','1 S City','3 S StateProvinceName',
      '5 S EnglishCountryRegionName','8 S PostalCode']);
    Import('DimCustomer',['0 I CustomerKey','1 I GeographyKey DimGeography','9 S MaritalStatus',
      '11 S Gender','16 S EnglishEducation','19 S EnglishOccupation','28 S CommuteDistance']);
    Import('DimReseller',['0 I ResellerKey','1 I GeographyKey DimGeography','4 S BusinessType',
      '5 S ResellerName','7 S OrderFrequency','11 S ProductLine']);
    Import('DimEmployee',['0 I EmployeeKey','9 S Title','19 S Gender','26 S DepartmentName']);
    Import('DimDate',['0 I DateKey','1 D FullDateAlternateKey','3 S EnglishDayNameOfWeek',
      '9 S EnglishMonthName','12 I MonthNumberOfYear','13 I CalendarQuarter','14 I CalendarYear']);
    // Only the order date drives DimDate. DueDate and ShipDate remain local axes.
    Import('FactInternetSales',['0 I ProductKey DimProduct','1 I OrderDateKey DimDate',
      '4 I CustomerKey DimCustomer','5 I PromotionKey DimPromotion','6 I CurrencyKey DimCurrency',
      '7 I SalesTerritoryKey DimSalesTerritory','8 S SalesOrderNumber','23 D OrderDate',
      '24 D DueDate','25 D ShipDate','18 F SalesAmount','11 I OrderQuantity','12 F UnitPrice',
      '13 F ExtendedAmount','14 F UnitPriceDiscountPct','15 F DiscountAmount',
      '17 F TotalProductCost','19 F TaxAmt','20 F Freight']);
    Import('FactResellerSales',['0 I ProductKey DimProduct','1 I OrderDateKey DimDate',
      '4 I ResellerKey DimReseller','5 I EmployeeKey DimEmployee','6 I PromotionKey DimPromotion',
      '7 I CurrencyKey DimCurrency','8 I SalesTerritoryKey DimSalesTerritory','9 S SalesOrderNumber',
      '24 D OrderDate','25 D DueDate','26 D ShipDate','19 F SalesAmount','12 I OrderQuantity',
      '13 F UnitPrice','14 F ExtendedAmount','15 F UnitPriceDiscountPct','16 F DiscountAmount',
      '18 F TotalProductCost','20 F TaxAmt','21 F Freight']);
    TStore.Save(DB,'..\..\sampledata\AdventureWorksDW');
  finally
    DB.Free;
    Zip.Free;
  end;
end;

begin
  try
    Run;
  except
    on E:Exception do begin Writeln(E.Message); ExitCode:=1; end;
  end;
end.
