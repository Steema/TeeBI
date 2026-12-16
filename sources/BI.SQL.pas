{*********************************************}
{  TeeBI Software Library                     }
{  SQL Language support                       }
{  Copyright (c) 2015-2026 by Steema Software }
{  All Rights Reserved                        }
{*********************************************}
unit BI.SQL;

interface

uses
  {System.}Classes, BI.Arrays, BI.DataItem, BI.DataSource, BI.Summary,
  BI.Expression, BI.Persist, BI.Expressions, BI.Arrays.Strings;

type
  ESQLParser=class(EBIException);

  TGetDataProc=
    {$IFDEF FPC}
    procedure(const AName:String; out AData:TDataItem) of object;
    {$ELSE}
    reference to procedure(const AName:String; out AData:TDataItem);
    {$ENDIF}

  // Converts an SQL string to its equivalent query (TDataSelect) or
  // summary (TSummary) object instance
  TSQLParser=class
  private
    FData : TDataItem;
    FError : TBIErrorProc;
    FOnGetData : TGetDataProc;
    FText : String;
    IAliasData : TDataItem;
    IAliasItems : TDataCursorItems;

    ILength,
    IPos : Integer;

    function CallDoError(const Sender:TObject; const Error:String):Boolean;
    class function DataOf(const AParent:TDataItem; const AData:String;
                          out AExp:TExpression):TDataItem; static;
    procedure DoError(const AError:String);
    function EndOfText:Boolean;
    function ErrorProc(const APos:Integer; const AMessage:String):Boolean;
    function GetExpression: String;
    function GetExpressions:TTextArray;
    class function IgnoreError(const Sender:TObject; const Error:String):Boolean;
    function NextIdent:String;
    function Optional(const AText:String):Boolean;
    function ParseWhere(const AData:TDataItem; const AWhere:String;
                        const SelectItems:TDataCursorItems=nil):TExpression;
    function ResolveWithAliases(const S:String; IsFunction:Boolean):TExpression;
    function ParseWithAliases(const AData:TDataItem; const Expression:String;
                              const SelectItems:TDataCursorItems):TExpression;
    procedure SkipDelimiters;

    {$IFDEF FPC}
    function SkipError(const APos:Integer; const AMessage:String):Boolean;
    {$ELSE}
    class function SkipError(const APos:Integer; const AMessage:String):Boolean; static;
    {$ENDIF}
  protected
    class function DataFromString(const AData:TDataItem; const S:String):TDataItem; static;
  public
    Constructor Create(const AData:TDataItem; const AText:String);

    function Calculate(const ErrorProc:TBIErrorProc=nil):TDataItem;
    class function DataFrom(const AProvider:TDataProvider): TDataItem; static;

    class function FindAggregate(var S:String; out Agg:TAggregate):Boolean; static;
    class function FindGroupByPart(var S:String; out APart:TDateTimePart):Boolean; static;
    class function GetFunction(var S:String; out AFunc:String):Boolean; static;

    function Parse(const ErrorProc:TBIErrorProc=nil):TDataProvider;

    class procedure ParseSort(const AData:TDataItem; var ASort:TSortItems; const AOrder:TTextArray;
                              const SQL:Boolean=False;
                              const Error:TBIErrorProc=nil;
                              const SelectItems:TDataCursorItems=nil;
                              const AllowExpressions:Boolean=False); static;

    class function StringToData(const AData:TDataItem; const S:String; const ErrorProc:TBIErrorProc=nil):TDataItem; static;

    property OnGetData:TGetDataProc read FOnGetData write FOnGetData;
  end;

  // Converts a query (TDataSelect) or summary (TSummary) object instance into
  // its equivalent SQL string
  TBISQL=record
  private
    class function FilterOf(const AFilter:TExpression):String; static;

    // Return the "equivalent" SQL script:
    class function From(const ASelect:TDataSelect):String; overload; static;

    // Return the "equivalent" SQL script:
    class function From(const ASummary:TSummary):String; overload; static;

    class function From(const AMain:TDataItem; const AData:TDataArray):String; overload; static;

    class function FromItems(const AMain:TDataItem; const AData:TDataArray):TDataArray; static;

    class function FromWhereFilter(const AMain:TDataItem;
                                   const AFilter:TExpression;
                                   const AData:TDataArray): String; static;

    class function Where(const AMain:TDataItem; const AData:TDataArray):String; static;
  public
    // Return the "equivalent" SQL script:
    class function From(const AProvider:TDataProvider):String; overload; static;

    // Parse SQL syntax, execute and return result
    class function From(const AData:TDataItem; const SQL:String;
                        const GetData:TGetDataProc=nil;
                        const ErrorProc:TBIErrorProc=nil):TDataItem; overload; static;

    // Parse SQL syntax and return provider
    class function ProviderFrom(const AData:TDataItem; const SQL:String;
                        const GetData:TGetDataProc=nil;
                        const ErrorProc:TBIErrorProc=nil):TDataProvider; overload; static;

    // Return SQL from AData Provider:
    class function From(const AData:TDataItem):String; overload; static;

    // Executes a query from SQL-like parameters, and returns the output data item
    class function QueryOf(const AData:TDataItem; const AQuery,AFilter,ADistinct: String): TDataItem; static;

    // Executes a summary-only query from SQL-like parameters, and returns the output data item
    class function SummaryOf(const AData:TDataItem; const ASummary,AHaving,AFilter: String): TDataItem; static;
  end;

  TBISQLSource=class(TBIFileSource)
  protected
    function DoImportFile(const FileName:String):TDataArray; override;
  public
    function Import(const Strings:TStrings):TDataArray; override;
    class function FileFilter: TFileFilters; override;
    class function Supports(const Extension: String): Boolean; override;
  end;

implementation

uses
  {$IFDEF FPC}
  BI.FPC,
  {$ENDIF}
  {System.}SysUtils, BI.Languages.English, BI.Query;

type
  TSQLDataItemOwner=class(TComponent)
  public
    Data : TDataItem;

    Destructor Destroy; override;
  end;

Destructor TSQLDataItemOwner.Destroy;
begin
  Data.Free;
  inherited;
end;

function IsQuoted(const S:String):Boolean;
begin
  result:=(Copy(S,1,1)='"') and (Copy(S,Length(S),1)='"');
end;

function EscapedName(const AName:String):String; overload;
begin
  if {(not IsQuoted(AName)) and} (Pos(' ',AName)>0) then
     result:='{'+AName+'}'
  else
     result:=AName;
end;

function EscapedName(const AData:TDataItem):String; overload;
begin
  result:=AData.Name;

  if not (AData is TExpressionColumn) then
     result:=EscapedName(result);
end;

function ParentAndName(const AItem:TDataItem):String;
begin
  if AItem=nil then
     result:='?' // raise ?
  else
  if (AItem.Parent=nil) or (AItem.Parent.Name='') then
     result:=EscapedName(AItem)
  else
     result:=EscapedName(AItem.Parent)+'.'+EscapedName(AItem);
end;

class function TBISQL.Where(const AMain:TDataItem; const AData:TDataArray):String;

  function FindDetail(const AItem:TDataItem):TDataItem;
  var tmp : TDataItem;
  begin
    // Pending: Use TDataHops to find the master-detail link between AMain and AItem

    if AMain<>nil then
    for tmp in AMain.Items.AsArray do
        if (tmp.Master<>nil) and (tmp.Master.Parent=AItem) then
           Exit(tmp);

    result:=nil;
  end;

  function LinkToData(const AItem:TDataItem):String;
  var tmp : TDataItem;
  begin
    tmp:=FindDetail(AItem);

    if tmp=nil then
       result:='' // raise !
    else
       result:=ParentAndName(tmp.Master)+'='+ParentAndName(tmp);
  end;

var t : Integer;
    tmpLink : String;
begin
  result:='';

  for t:=0 to AData.Count-1 do
  begin
    tmpLink:=LinkToData(AData[t]);

    if tmpLink<>'' then
    begin
      if result<>'' then
         result:=result+' and ';

      if AData.Count=1 then
         result:=result+tmpLink
      else
         result:=result+'('+tmpLink+')';
    end;
  end;
end;

class function TBISQL.FromItems(const AMain:TDataItem; const AData:TDataArray):TDataArray;

  function IsValidFrom(const AData:TDataItem):Boolean;
  begin
    result:=(AData<>nil) and (AData<>AMain) and (not AData.IsChildOf(AMain));
  end;

var t : Integer;
    tmp : TDataItem;
begin
  result:=nil;

  result.Add(AMain);

  for t:=0 to AData.Count-1 do
  begin
    tmp:=AData[t];

    if tmp.Kind<>TDataKind.dkUnknown then
       tmp:=tmp.Parent;

    if IsValidFrom(tmp) then
       if not result.Exists(tmp) then
          result.Add(tmp);
  end;
end;

class function TBISQL.From(const AMain:TDataItem; const AData:TDataArray):String;
var t,
    tmpCount : Integer;
begin
  tmpCount:=AData.Count;

  if tmpCount=0 then
     result:=' from ?'
  else
  begin
    result:=' from ';

    for t:=0 to tmpCount-1 do
    begin
      if t>0 then
         result:=result+', ';

      result:=result+From(AData[t]);
    end;
  end;
end;

function NameOfItem(const AMain,AItem:TDataItem; var AData:TDataArray):String;
begin
  if (AItem.Parent<>nil) and (AItem.Parent=AMain) then
     result:=EscapedName(AItem)
  else
  if AItem.Parent=nil then
     result:=EscapedName(AItem)
  else
  begin
    if not AData.Exists(AItem.Parent) then
       AData.Add(AItem.Parent);

    result:=ParentAndName(AItem);
  end;
end;

class function TBISQL.FilterOf(const AFilter:TExpression):String;
begin
  if AFilter=nil then
     result:=''
  else
     result:=AFilter.ToString;
end;

{ TBISQL }

function AsName(const AName:String):String;
begin
  if AName='' then
     result:=''
  else
     result:=' as '+EscapedName(AName);
end;

class function TBISQL.FromWhereFilter(const AMain:TDataItem;
                                      const AFilter:TExpression;
                                      const AData:TDataArray): String;
var tmpFilter,
    tmpWhere : String;
begin
  result:=From(AMain,AData);

  tmpWhere:=Where(AMain,AData);

  if tmpWhere<>'' then
     result:=result+' where '+tmpWhere;

  tmpFilter:=FilterOf(AFilter);

  if tmpFilter<>'' then
     if tmpWhere='' then
        result:=result+' where '+tmpFilter
     else
        result:=result+' and ('+tmpFilter+')';
end;

class function TBISQL.From(const ASelect: TDataSelect): String;
var
  tmpData : TDataArray;

  function OrderBy(const ASort:TSortItems):String;
  var t,
      tmpCount : Integer;
      tmp : String;
      Item : TDataCursorItem;
  begin
    result:='';

    tmpCount:=0;

    for t:=0 to High(ASort.Items) do
    if ASort.Items[t].Active then
    begin
      if tmpCount=0 then
         result:='order by '
      else
         result:=result+', ';

      if ASort.Items[t].Data is TExpressionColumn then
         tmp:=TExpressionColumn(ASort.Items[t].Data).Expression.ToString
      else
         tmp:=NameOfItem(ASelect.Data,ASort.Items[t].Data,tmpData);

      for Item in ASelect.Items do
          if Item.Active and (Item.Data=ASort.Items[t].Data) and (Item.Name<>'') then
          begin
            tmp:=EscapedName(Item.Name);
            Break;
          end;

      result:=result+tmp;

      if ASort.Items[t].Descending then
         result:=result+' desc';

      Inc(tmpCount);
    end;
  end;

  function ActiveSelectName(const AIndex:Integer):String;
  var tmp : Integer;
      tmpItem : TDataCursorItem;
  begin
    tmp:=0;

    for tmpItem in ASelect.Items do
        if tmpItem.Active then
        begin
          if tmp=AIndex then
             Exit(tmpItem.Name);

          Inc(tmp);
        end;

    result:='';
  end;

  function SelectedItems:String;

    function ItemToString(const AIndex:Integer; const AItem:TDataItem):String;
    begin
      if ASelect.Data=AItem then
         result:=EscapedName(AItem)+'.*'
      else
         result:=NameOfItem(ASelect.Data,AItem,tmpData)+AsName(ActiveSelectName(AIndex));
    end;

  var t,
      L : Integer;
  begin
    L:=Length(tmpData);

    if (L=1) and tmpData[0].AsTable then
       result:=' *'
    else
    begin
      result:='';

      for t:=0 to L-1 do
      begin
        result:=result+' '+ItemToString(t,tmpData[t]);

        if t<L-1 then
           result:=result+',';
      end;
    end;
  end;

var tmp : TDataItem;
    tmpFrom : TDataArray;
begin
  if (ASelect=nil) or (Length(ASelect.DataItems)=0) then
     result:=''
  else
  begin
    result:='select';

    if ASelect.Distinct then
       result:=result+' distinct';

    tmp:=ASelect.MainData;

    tmpData:=ASelect.DataItems;

    result:=result+SelectedItems;

    tmpFrom:=FromItems(tmp,tmpData);

    result:=result+FromWhereFilter(tmp,ASelect.Filter,tmpFrom);

    if ASelect.SortBy.Items<>nil then
       result:=result+' '+OrderBy(ASelect.SortBy);

    if ASelect.Max>0 then
       result:=result+' limit '+IntToStr(ASelect.Max);

    if ASelect.Start>0 then
       result:=result+' offset '+IntToStr(ASelect.Start);
  end;
end;

class function TBISQL.From(const ASummary: TSummary): String;
var
  tmpData : TDataArray;

  function MeasureOf(const AMeasure:TMeasure):String;
  var tmp : TDataItem;
      NumberFormat : TFormatSettings;
  begin
    result:=AMeasure.Aggregate.ToString+'(';

    tmp:=AMeasure.RealData;

    if tmp=nil then
    begin
      if AMeasure.Expression<>nil then
         result:=result+AMeasure.Expression.ToString
    end
    else
    if tmp.AsTable then
       result:=result+'*'
    else
       result:=result+NameOfItem(ASummary.MainData,tmp,tmpData);

    if (AMeasure.Aggregate=TAggregate.Percentile) and (AMeasure.Percentile<>90) then
    begin
      NumberFormat:=FormatSettings;
      NumberFormat.DecimalSeparator:='.';
      result:=result+', '+FloatToStr(AMeasure.Percentile,NumberFormat);
    end;

    result:=result+')'+AsName(AMeasure.Name);
  end;

  function GroupBy(const By:TGroupBys; const AddAsName:Boolean):String;
  var t : Integer;
      tmp : String;
      tmpReal : TDataItem;
  begin
    result:='';

    for t:=0 to By.Count-1 do
    begin
      if t>0 then
         result:=result+',';

      tmpReal:=By[t].RealData;

      if tmpReal=nil then
      begin
        if By[t].Expression<>nil then
           tmp:='('+By[t].Expression.ToString+')';
      end
      else
         tmp:=NameOfItem(ASummary.MainData,tmpReal,tmpData);

      if By[t].DatePart=TDateTimePart.None then
         result:=result+' '+tmp
      else
         result:=result+' '+By[t].DatePart.ToCode+'('+tmp+')';

      if AddAsName then
         result:=result+AsName(By[t].Name);
    end;
  end;

var t : Integer;
begin
  if (ASummary=nil) or ((ASummary.Measures.Count=0) and (ASummary.By.Count=0)) then
     result:=''
  else
  begin
    ASummary.Prepare;

    tmpData.Add(ASummary.MainData);

    result:='select';

    if ASummary.By.Count>0 then
       result:=result+GroupBy(ASummary.By,True);

    if ASummary.Measures.Count>0 then
    begin
      if ASummary.By.Count>0 then
         result:=result+',';

      for t:=0 to ASummary.Measures.Count-1 do
      begin
        if t>0 then
           result:=result+',';

        result:=result+' '+MeasureOf(ASummary.Measures[t]);
      end;
    end;

    result:=result+FromWhereFilter(ASummary.MainData,ASummary.Filter,tmpData);

    // Add pending hops:
    {
    for t:=0 to High(ASummary.Hops.Data) do
        if not tmpData.Exists(ASummary.Hops.Data[t]) then
           tmpData.Add(ASummary.Hops.Data[t]);
    }


    if ASummary.By.Count>0 then
       result:=result+' group by'+GroupBy(ASummary.By,False);
  end;
end;

class function TBISQL.ProviderFrom(const AData:TDataItem; const SQL: String;
                           const GetData:TGetDataProc=nil;
                           const ErrorProc:TBIErrorProc=nil): TDataProvider;
var tmp : TSQLParser;
begin
  tmp:=TSQLParser.Create(AData,SQL);
  tmp.OnGetData:=GetData;
  try
    result:=tmp.Parse(ErrorProc);
  finally
    tmp.Free;
  end;
end;

class function TBISQL.From(const AData:TDataItem; const SQL: String;
                           const GetData:TGetDataProc=nil;
                           const ErrorProc:TBIErrorProc=nil): TDataItem;
begin
  result:=TSQLParser.DataFrom(ProviderFrom(AData,SQL,GetData,ErrorProc));
end;

class function TBISQL.From(const AData: TDataItem): String;
begin
  if AData.Provider=nil then
     result:=''
  else
  begin
    result:=From(AData.Provider);

    if result<>'' then
       result:='( '+result+' )';
  end;

  if result='' then
     result:=EscapedName(AData);
end;

type
  TBIQueryAccess=class(TBIQuery);

class function TBISQL.From(const AProvider: TDataProvider): String;
var tmp : TDataProvider;
begin
  if AProvider is TBIQuery then
     tmp:=TBIQueryAccess(AProvider).CreateProvider
  else
     tmp:=AProvider;

  try
    if tmp is TDataSelect then
       result:=From(tmp as TDataSelect)
    else
    if tmp is TSummary then
       result:=From(tmp as TSummary)
    else
       result:='';
  finally
    if tmp<>AProvider then
       tmp.Free;
  end;
end;

{ TSQLParser }

Constructor TSQLParser.Create(const AData:TDataItem; const AText: String);
begin
  inherited Create;

  FData:=AData;
  FText:=AText;

  ILength:=Length(FText);

  if ILength>0 then
     IPos:=1;
end;

procedure TSQLParser.DoError(const AError: String);
var tmp : String;
begin
  tmp:='SQL Parse Error: '+AError+' at position: '+IntToStr(IPos);

  if (not Assigned(FError)) or (not FError(Self,tmp)) then
     raise ESQLParser.Create(tmp);
end;

function TSQLParser.CallDoError(const Sender:TObject; const Error:String):Boolean;
begin
  DoError(Error);
  result:=True;
end;

function TSQLParser.EndOfText:Boolean;
begin
  result:=(IPos>ILength) or (ILength=0);
end;

function IsClause(const AText:String):Boolean;
begin
  result:=SameText(AText,'select') or
          SameText(AText,'from') or
          SameText(AText,'group') or
          SameText(AText,'order') or
          SameText(AText,'sort') or  // <-- alias to "order"
          SameText(AText,'where') or
          SameText(AText,'having') or
          SameText(AText,'limit') or
          SameText(AText,'offset');
end;

function TSQLParser.GetExpressions:TTextArray;
var tmp : String;
    L,Old : Integer;
    tmpExp : String;
    AfterComma : Boolean;
begin
  result:=nil;

  tmpExp:='';
  AfterComma:=False;

  while not EndOfText do
  begin
    Old:=IPos;

    tmp:=Trim(NextIdent);

    if (tmp='') or IsClause(tmp) then
    begin
      IPos:=Old;

      // Pending: Parse recurvise "select"

      break;
    end
    else
    begin
      L:=Length(tmp);

      if tmp[L]=',' then
      begin
        tmp:=Trim(tmpExp+' '+Copy(tmp,1,L-1));

        if tmp='' then
           DoError('Missing expression before comma')
        else
           result.Append(tmp);

        tmpExp:='';
        AfterComma:=True;
      end
      else
      begin
        tmpExp:=tmpExp+' '+tmp;
        AfterComma:=False;
      end;
    end;
  end;

  tmpExp:=Trim(tmpExp);

  if tmpExp<>'' then
     result.Append(tmpExp)
  else
  if AfterComma then
     DoError('Missing expression after comma');
end;

function TSQLParser.GetExpression: String;
var tmp : String;
    Old : Integer;
begin
  result:='';

  while not EndOfText do
  begin
    Old:=IPos;

    tmp:=Trim(NextIdent);

    if (tmp='') or IsClause(tmp) then
    begin
      IPos:=Old;
      break;
    end
    else
      result:=result+' '+tmp;
  end;

  result:=Trim(result);
end;

procedure TSQLParser.SkipDelimiters;
begin
  while not EndOfText do
  begin
    case FText[IPos] of
      ' ',
      #13,#9,
      #10 : Inc(IPos);
    else
      break;
    end;
  end;
end;

function TSQLParser.NextIdent:String;
var Ch : Char;
    InBreak : Boolean;
    Quote : Char;
    Parens : Integer;
begin
  Quote:=#0;
  InBreak:=False;

  result:='';

  Parens:=0;

  while not EndOfText do
  begin
    Ch:=FText[IPos];

    case Ch of
      '(' : begin
              result:=result+Ch;

              if (Quote=#0) and (not InBreak) then
                 Inc(Parens);
            end;
      ')' : begin
              result:=result+Ch;

              if (Quote=#0) and (not InBreak) then
              begin
                if Parens=0 then
                   DoError('Unexpected closing parenthesis');

                Dec(Parens);
              end;
            end;

      ',' : if (Quote=#0) and (not InBreak) and (Parens=0) then
            begin
              result:=result+Ch;
              Inc(IPos);
              break;
            end
            else
              result:=result+Ch;

      ' ',
      #13,#9,
      #10 : if (Quote<>#0) or InBreak or (Parens>0) then
               result:=result+Ch
            else
               break;

      '"','''' : begin
              result:=result+Ch;

              if not InBreak then
              begin
                if Quote=#0 then
                   Quote:=Ch
                else
                if Quote=Ch then
                begin
                  // A doubled quote is an escaped quote, not the end.
                  if (IPos<ILength) and (FText[IPos+1]=Ch) then
                  begin
                    Inc(IPos);
                    result:=result+Ch;
                  end
                  else
                    Quote:=#0;
                end;
              end;
            end;

      '{' : begin
              result:=result+Ch;

              if (Quote=#0) and (not InBreak) then
                 InBreak:=True;
            end;

      '}' : begin
              result:=result+Ch;

              if (Quote=#0) and InBreak then
                 InBreak:=False;
            end;
    else
      result:=result+Ch;
    end;

    Inc(IPos);
  end;

  if Quote<>#0 then
     DoError('Unterminated quoted text');

  if InBreak then
     DoError('Unterminated escaped name');

  if Parens<>0 then
     DoError('Unbalanced parentheses');

  SkipDelimiters;
end;

function TSQLParser.Optional(const AText: String): Boolean;
var Old : Integer;
begin
  Old:=IPos;
  result:=SameText(NextIdent,AText);

  if not result then
     IPos:=Old;
end;

function FunctionClose(const S:String; const Opening:Integer):Integer;
var I,Depth : Integer;
    Quote : Char;
begin
  Depth:=0;
  Quote:=#0;
  for I:=Opening to Length(S) do
      if Quote<>#0 then
      begin
        if S[I]=Quote then
           Quote:=#0;
      end
      else
      case S[I] of
        '"','''': Quote:=S[I];
        '{': Quote:='}';
        '(': Inc(Depth);
        ')': begin
               Dec(Depth);
               if Depth=0 then
                  Exit(I);
             end;
      end;
  result:=0;
end;

class function TSQLParser.GetFunction(var S:String; out AFunc:String):Boolean;
var Opening,Closing : Integer;
begin
  Opening:=Pos('(',S);
  if Opening=0 then
     Exit(False);

  AFunc:=Trim(Copy(S,1,Opening-1));
  Closing:=FunctionClose(S,Opening);
  result:=(AFunc<>'') and (Closing>Opening);
  if result then
     S:=Copy(S,Opening+1,Closing-Opening-1);
end;

function ReplaceDots(const S:String):String;
begin
  result:=StringReplace(S,'.','|',[rfReplaceAll]);
end;

{$IFDEF FPC}
function TSQLParser.SkipError(const APos:Integer; const AMessage:String):Boolean;
{$ELSE}
class function TSQLParser.SkipError(const APos:Integer; const AMessage:String):Boolean;
{$ENDIF}
begin
  result:=True;
end;

class function TSQLParser.IgnoreError(const Sender:TObject; const Error:String):Boolean;
begin
  result:=True; // <-- do not raise error
end;

class function TSQLParser.DataFromString(const AData:TDataItem; const S:String):TDataItem;
begin
  result:=TSQLParser.StringToData(AData,S,IgnoreError);
end;

class function TSQLParser.StringToData(const AData:TDataItem; const S:String; const ErrorProc:TBIErrorProc):TDataItem;
var tmp : String;
begin
  if SameText(AData.Name,S) then
     result:=AData
  else
  if Pos('|',S)>0 then
     result:=TStore.OriginToData(AData,TStore.DefaultName,S,ErrorProc)
  else
  begin
    result:=AData.Items.Find(S);

    if result=nil then
    begin
      tmp:=TStore.OriginOf(AData,TStore.DefaultName);
      result:=TStore.OriginToData(nil,TStore.DefaultName,tmp+'|'+ReplaceDots(S),ErrorProc);
    end;
  end;
end;

function SplitIdents(const S:String):TArrayOfStrings{TStringArray};
var tmp : TSQLParser;
    tmpS : String;
begin
  result:=nil;

  tmp:=TSQLParser.Create(nil,S);
  try
    while not tmp.EndOfText do
    begin
      tmpS:=tmp.NextIdent;

      if tmpS<>'' then
         result.Add(tmpS);
    end;
  finally
    tmp.Free;
  end;
end;

function ParseSortDirection(const S:String; out IsAscending:Boolean):Boolean;
begin
  result:=True;

  if S='' then
     IsAscending:=True
  else
  if SameText(S,'ascending') or SameText(S,'asc') then
     IsAscending:=True
  else
  if SameText(S,'descending') or SameText(S,'desc') then
     IsAscending:=False
  else
     result:=False;
end;

function ValidSQLSortParts(const Parts:TStringArray):Boolean;
var Ascending : Boolean;
begin
  case Length(Parts) of
    1: result:=True;
    2: result:=ParseSortDirection(Parts[1],Ascending);
    3: result:=SameText(Parts[2],'case') and ParseSortDirection(Parts[1],Ascending);
  else
    result:=False;
  end;
end;

class procedure TSQLParser.ParseSort(const AData:TDataItem; var ASort: TSortItems; const AOrder: TTextArray;
                                     const SQL:Boolean;
                                     const Error:TBIErrorProc;
                                     const SelectItems:TDataCursorItems;
                                     const AllowExpressions:Boolean);

  function GetSortParts(const S:String):TStringArray;
  var Count, I : Integer;
      Ascending : Boolean;
      Operand : TArithmeticOperand;
      Expression : String;
  begin
    if not SQL then
       Exit(TArrayOfStrings{TStringArray}.Split(S,':'));

    result:=SplitIdents(S);
    if AllowExpressions and (Length(result)>1) and
       TArithmeticOperand.FromString(result[1],Operand) then
    begin
      Count:=Length(result);
      if SameText(result[Count-1],'case') then
         Dec(Count);
      if ParseSortDirection(result[Count-1],Ascending) then
         Dec(Count);

      Expression:=result[0];
      for I:=1 to Count-1 do
          Expression:=Expression+' '+result[I];

      for I:=Count to High(result) do
          result[I-Count+1]:=result[I];

      SetLength(result,Length(result)-Count+1);
      result[0]:=Expression;
    end;
  end;

  function GuessIgnoreCase(const ASort:TStringArray):Boolean;
  begin
    // Custom syntax "case"
    if Length(ASort)>2 then
    begin
      if SameText(ASort[2],'case') then
         result:=True
      else
         result:=False
    end
    else
      result:=False;
  end;

  procedure WrongSort(const S:String);
  begin
    if Assigned(Error) then
       Error(nil,Format(BIMsg_Summary_ErrorSortParameter,[S]))
    else
       raise EBIException.CreateFmt(BIMsg_Summary_ErrorSortParameter,[S]);
  end;

  function FindAlias(const Name:String):TDataItem;
  var Item : TDataCursorItem;
      AliasName : String;
  begin
    AliasName:=Name;
    if (Length(Name)>1) and (Name[1]='{') and (Name[Length(Name)]='}') then
       AliasName:=Copy(Name,2,Length(Name)-2);

    for Item in SelectItems do
        if Item.Active and (Item.Name<>'') and SameText(Item.Name,AliasName) then
           Exit(Item.Data);

    result:=nil;
  end;

var tmp : String;
    tmpData : TDataItem;
    tmpSort : TStringArray;
    tmpAscending : Boolean;
    tmpExp : TExpression;
    OwnedData : IInterface;
begin
  ASort.Clear;

  if AOrder<>nil then
    for tmp in AOrder do
    begin
      tmpSort:=GetSortParts(tmp);

      if SQL and (not ValidSQLSortParts(tmpSort)) then
      begin
        WrongSort(tmp);
        Continue;
      end;

      if Length(tmpSort)>0 then
      begin
        OwnedData:=nil;
        tmpData:=FindAlias(tmpSort[0]);

        if tmpData=nil then
        begin
          tmpData:=DataOf(AData,tmpSort[0],tmpExp);
          if AllowExpressions and (tmpData=nil) and (tmpExp<>nil) then
          begin
            tmpData:=TExpressionColumn.Create(tmpExp);
            OwnedData:=tmpData;
            tmpData.Name:=tmpSort[0];
          end
          else
             tmpExp.Free;
        end;

        if tmpData=nil then
           WrongSort(tmp)
        else
        begin
          tmpAscending:=True;
          if (Length(tmpSort)>1) and (not ParseSortDirection(tmpSort[1],tmpAscending)) then
             WrongSort(tmp)
          else
          begin
            ASort.Add(tmpData,tmpAscending,GuessIgnoreCase(tmpSort));
            if OwnedData<>nil then
               ASort.Items[High(ASort.Items)].OwnedData:=OwnedData;
          end;
        end;
      end
      else
        WrongSort(tmp);
    end;
end;

class function TSQLParser.FindAggregate(var S:String; out Agg:TAggregate):Boolean;
var tmp : String;
begin
  if GetFunction(S,tmp) then
     result:=TAggregate.FromString(tmp,Agg)
  else
     result:=False;
end;

class function TSQLParser.FindGroupByPart(var S:String; out APart:TDateTimePart):Boolean;
var tmp,Argument : String;
begin
  Argument:=S;
  result:=GetFunction(Argument,tmp) and TDateTimePart.FromString(tmp,APart);
  if result then
     S:=Argument;
end;

class function TSQLParser.DataFrom(const AProvider:TDataProvider): TDataItem;
begin
  if AProvider=nil then
     result:=nil
  else
     result:=TDataItem.Create(AProvider);
end;

function TSQLParser.Calculate(const ErrorProc:TBIErrorProc=nil): TDataItem;
begin
  result:=DataFrom(Parse(ErrorProc));
end;

function UnBracket(const S:String):String;
begin
  if (Copy(S,1,1)='{') and (Copy(S,Length(S),1)='}') then
     result:=Copy(S,2,Length(S)-2)
  else
     result:=S;
end;

class function TSQLParser.DataOf(const AParent:TDataItem; const AData:String; out AExp:TExpression):TDataItem;

  function TryFindSubData(AParent:TDataItem; AName:String):TDataItem;
  var i : Integer;
      tmpExp : TExpression;
      tmp : String;
  begin
    result:=nil;

    i:=Pos('.',AName);

    if i>0 then
    begin
      AParent.Load;

      repeat
        i:=Pos('.',AName);

        if i>0 then
        begin
          tmp:=Copy(AName,1,i-1);

          AParent:=DataOf(AParent,tmp,tmpExp);

          if AParent=nil then
          begin
            tmpExp.Free;
            Exit;
          end
          else
             Delete(AName,1,i);
        end;

      until i=0;

      if AName<>'' then
         AParent:=DataOf(AParent,AName,tmpExp);

      result:=AParent;
    end;
  end;

var tmpData : TDataItem;
    tmpS : String;

    {$IFDEF FPC}
    tmp : TSQLParser;
    {$ENDIF}
begin
  AExp:=nil;

  if AData='*' then
     result:=AParent
  else
  begin
    tmpS:=UnBracket(AData);

    if AParent=nil then
       result:=nil
    else
       result:=TryFindSubData(AParent,tmpS);

    if result=nil then
       if AParent<>nil then
          result:=TSQLParser.DataFromString(AParent{FData},tmpS);
  end;

  if result=nil then
  begin
    tmpData:=AParent;

    {$IFDEF FPC}
    tmp:=TSQLParser.Create(nil,'');
    try
      AExp:=TDataExpression.FromString(tmpData,AData,tmp.SkipError);
    finally
      tmp.Free;
    end;
    {$ELSE}
    AExp:=TDataExpression.FromString(tmpData,AData,SkipError);
    {$ENDIF}

    if AExp is TDataItemExpression then
    begin
      result:=TDataItemExpression(AExp).Data;
      AExp.Free;
      AExp:=nil;
    end;
  end;
end;

function TSQLParser.ErrorProc(const APos:Integer; const AMessage:String):Boolean;
begin
  result:=CallDoError(Self,AMessage);
end;

function TSQLParser.ResolveWithAliases(const S:String; IsFunction:Boolean):TExpression;
var
  Item : TDataCursorItem;
  Name : String;
begin
  if IsFunction then
  begin
    result:=TDataFunctions.TryParse(S);
    if result=nil then
       ErrorProc(-1,Format(BIMsg_ExpressionFunctionMissing,[S]));
  end
  else
  begin
    Name:=UnBracket(S);
    for Item in IAliasItems do
        if Item.Active and (Item.Name<>'') and SameText(Item.Name,Name) then
        begin
          if Item.Data is TExpressionColumn then
             Exit(TExpression.Clone(TExpressionColumn(Item.Data).Expression));

          Exit(TDataItemExpression.Create(Item.Data));
        end;

    result:=TDataExpression.Resolver(IAliasData,S,ErrorProc);
  end;
end;

function TSQLParser.ParseWhere(const AData:TDataItem; const AWhere:String;
                               const SelectItems:TDataCursorItems):TExpression;
begin
  if SelectItems=nil then
     Exit(TDataFilter.FromString(AData,AWhere,ErrorProc));

  result:=TDataFilter.VerifyLogical(ParseWithAliases(AData,AWhere,SelectItems),AWhere,ErrorProc);
end;

function TSQLParser.ParseWithAliases(const AData:TDataItem; const Expression:String;
                                     const SelectItems:TDataCursorItems):TExpression;
begin
  IAliasData:=AData;
  IAliasItems:=SelectItems;
  try
    result:=TExpression.FromString(Expression,ResolveWithAliases,ErrorProc);
  finally
    IAliasItems:=nil;
    IAliasData:=nil;
  end;
end;

function UnParen(const S:String):String;
begin
  result:=Trim(S);

  while (Copy(result,1,1)='(') and (Copy(result,Length(result),1)=')') do
    result:=Trim(Copy(result,2,Length(result)-2));
end;

type
  TSummaryAccess=class(TSummary);
  TDataCursorAccess=class(TDataCursor);

function TSQLParser.Parse(const ErrorProc:TBIErrorProc=nil): TDataProvider;
var
  tmpSum : TSummary;
  Expressions, Aliases : TTextArray;
  tmpFrom,
  tmpOwnedFrom : TDataArray;

  function ExtractAlias(var Expression:String; out AliasName:String):Boolean;
  var
    Parser : TSQLParser;
    Token : String;
    TokenStart : Integer;
  begin
    result:=True;
    AliasName:='';
    Parser:=TSQLParser.Create(nil,Expression);
    try
      while not Parser.EndOfText do
      begin
        TokenStart:=Parser.IPos;
        Token:=Parser.NextIdent;
        if SameText(Token,'as') then
        begin
          AliasName:=UnBracket(Parser.NextIdent);
          Expression:=Trim(Copy(Expression,1,TokenStart-1));
          result:=(AliasName<>'') and (Expression<>'') and Parser.EndOfText;
          if not result then
             DoError('Invalid SELECT alias');
          Exit;
        end;
      end;
    finally
      Parser.Free;
    end;
  end;

  function ParseAliases:Boolean;
  var t, Previous : Integer;
  begin
    SetLength(Aliases,Length(Expressions));
    for t:=0 to High(Expressions) do
    begin
      if not ExtractAlias(Expressions[t],Aliases[t]) then
         Exit(False);

      if Aliases[t]<>'' then
         for Previous:=0 to t-1 do
             if SameText(Aliases[Previous],Aliases[t]) then
             begin
               DoError('Duplicate SELECT alias: '+Aliases[t]);
               Exit(False);
             end;
    end;

    result:=True;
  end;

  function FirstFrom:TDataItem;
  begin
    if Length(tmpFrom)>0 then
       result:=tmpFrom[0]
    else
    if FData=nil then
    begin
      DoError('Missing from clause');
      result:=nil; // skip warning
    end
    else
      result:=FData;
  end;

  function CreateGroup(const S:String):TGroupBy;
  var tmp : TDataItem;
      tmpExp : TExpression;
  begin
    tmp:=DataOf(FirstFrom,S,tmpExp);

    if tmp=nil then
    begin
      if tmpExp=nil then
      begin
        DoError('Cannot find data: '+S);
        result:=nil;
      end
      else
         result:=tmpSum.AddGroupBy(tmpExp);
    end
    else
      result:=tmpSum.AddGroupBy(tmp);
  end;

  procedure AddGroupBy(var AGroup:String);
  var tmpPart : TDateTimePart;
      tmp : TGroupBy;
  begin
    if TSQLParser.FindGroupByPart(AGroup,tmpPart) then
    begin
      tmp:=CreateGroup(AGroup);

      if tmp<>nil then
         tmp.DatePart:=tmpPart;
    end
    else
       CreateGroup(AGroup);
  end;

var
  OrderBy,
  Groups,
  FromData : TTextArray;

  Offset,
  Limit : TInteger;

  Having,
  Where : String;

  procedure ParseText;
  type
    TClause=(FromClause,GroupClause,SortClause,WhereClause,HavingClause,LimitClause,OffsetClause);
  var
    Seen : set of TClause;

    procedure CheckClause(const Clause:TClause; const Name:String);
    begin
      if Clause in Seen then
         DoError('Duplicate '+Name+' clause');

      Include(Seen,Clause);
    end;

    function RequiredList(const Name:String):TTextArray;
    begin
      result:=GetExpressions;
      if Length(result)=0 then
         DoError('Missing expression after '+Name);
    end;

    function RequiredExpression(const Name:String):String;
    begin
      result:=GetExpression;
      if result='' then
         DoError('Missing expression after '+Name);
    end;

    function PositiveInteger(const AClause:String):Integer;
    var tmp : String;
    begin
      tmp:=GetExpression;

      if (not TryStrToInt(tmp,result)) or (result<=0) then
      begin
        DoError(AClause+' must be a positive number greater than zero');
        result:=0;
      end;
    end;

  begin
    Seen:=[];
    if not EndOfText then
    repeat
      if Optional('from') then
      begin
        CheckClause(FromClause,'FROM');
        // Generated SQL can have an unnamed source supplied by the caller.
        if FData=nil then
           FromData:=RequiredList('FROM')
        else
           FromData:=GetExpressions;
      end
      else
      if Optional('group') then
      begin
        CheckClause(GroupClause,'GROUP BY');
        if SameText(NextIdent,'by') then
           Groups:=RequiredList('GROUP BY')
        else
           DoError('"By" missing');
      end
      else
      if Optional('order') or Optional('sort') then
      begin
        CheckClause(SortClause,'ORDER BY or SORT BY');
        if SameText(NextIdent,'by') then
           OrderBy:=RequiredList('ORDER BY or SORT BY')
        else
           DoError('"By" missing');
      end
      else
      if Optional('where') then
      begin
        CheckClause(WhereClause,'WHERE');
        Where:=RequiredExpression('WHERE');
      end
      else
      if Optional('having') then
      begin
        CheckClause(HavingClause,'HAVING');
        Having:=RequiredExpression('HAVING');
      end
      else
      if Optional('limit') then
      begin
        CheckClause(LimitClause,'LIMIT');
        Limit:=PositiveInteger('Limit');
      end
      else
      if Optional('offset') then
      begin
        CheckClause(OffsetClause,'OFFSET');
        Offset:=PositiveInteger('Offset');
      end
      else
      begin
        DoError('Unexpected');
        break;
      end;

    until EndOfText;
  end;

  procedure TrySummary;
    function SumArgument(const ASelectItem,AArgument:String):String;
    var ClosingParen : Integer;
        Suffix, Divisor : String;
        Value : Extended;
    begin
      result:=AArgument;
      ClosingParen:=FunctionClose(ASelectItem,Pos('(',ASelectItem));
      Suffix:=Trim(Copy(ASelectItem,ClosingParen+1,Length(ASelectItem)));

      if Copy(Suffix,1,1)<>'/' then
         Exit;

      Divisor:=Trim(Copy(Suffix,2,Length(Suffix)));

      if (not TryStrToFloat(Divisor,Value)) or (Value=0) then
         DoError('SUM division requires a nonzero numeric constant')
      else
         // Dividing every term by the same constant divides the sum by it.
         result:='('+AArgument+') / ('+Divisor+')';
    end;

  var t : Integer;
      tmp : String;
      tmpAgg: TAggregate;
      tmpData : TDataItem;
      tmpExp : TExpression;
      tmpFirst : TDataItem;
      Measure : TMeasure;
      ArgumentParser : TSQLParser;
      Arguments : TTextArray;
      PercentileValue : Double;
  begin
    tmpFirst:=FirstFrom;

    for t:=Low(Expressions) to High(Expressions) do
    begin
      tmp:=Expressions[t];

      // Not implemented yet:
      // expressions within aggregates, like:  Sum(Foo)*123

      if TSQLParser.FindAggregate(tmp,tmpAgg) then
      begin
        if tmpAgg=TAggregate.Sum then
           tmp:=SumArgument(Expressions[t],tmp);

        PercentileValue:=90;
        if tmpAgg=TAggregate.Percentile then
        begin
          ArgumentParser:=TSQLParser.Create(nil,tmp);
          try
            Arguments:=ArgumentParser.GetExpressions;
          finally
            ArgumentParser.Free;
          end;

          if Length(Arguments)=2 then
          begin
            tmp:=Arguments[0];
            if not TryStrToFloat(Arguments[1],PercentileValue) then
            begin
              DoError('Invalid percentile');
              Exit;
            end;
          end
          else
          if Length(Arguments)<>1 then
          begin
            DoError('Percentile requires a value and an optional percentile');
            Exit;
          end;

          if not ((PercentileValue>=0) and (PercentileValue<=100)) then
          begin
            DoError('Percentile must be between 0 and 100');
            Exit;
          end;
        end;

        if tmpSum=nil then
           tmpSum:=TSummary.Create(nil);

        tmpData:=DataOf(tmpFirst,tmp,tmpExp);

        if tmpData=nil then
           if tmpExp=nil then
           begin
             DoError('Missing data. '+tmp);
             break;
           end
           else
              Measure:=tmpSum.AddMeasure(tmpExp,tmpAgg)
        else
           Measure:=tmpSum.AddMeasure(tmpData,tmpAgg);

        if tmpAgg=TAggregate.Percentile then
           Measure.Percentile:=PercentileValue;

        if Aliases[t]<>'' then
           Measure.Name:=Aliases[t];
      end
      else
      if tmpSum=nil then
         tmpSum:=TSummary.Create(nil);
    end;

    if tmpSum<>nil then
    begin
      if tmpSum.Measures.Count=0 then
      begin
        // No Measures, it means its not a summary, but a select
        tmpSum.Free;
        tmpSum:=nil;
      end
      else
      begin
        TSQLParser.ParseSort(tmpFirst,tmpSum.SortBy,OrderBy,True,CallDoError);

        if Where<>'' then
        begin
          if tmpFrom<>nil then
             tmpData:=tmpFrom[0]
          else
             tmpData:=FData;

          TSummaryAccess(tmpSum).SetDirectFilter(ParseWhere(tmpData,Where));
        end;

        if Having<>'' then
           tmpSum.Having.Add(Having);
      end;
    end;
  end;

  function SearchInData(const AName:String):TDataItem;
  begin
    if FData=nil then
       result:=nil
    else
    if SameText(FData.Name,AName) then
       result:=FData
    else
       result:=FData.Items.Find(AName);
  end;

  function ParseFrom:Boolean;
  var t : Integer;
      tmp : TDataItem;
      SourceText : String;
      Nested : TSQLParser;
  begin
    tmpFrom:=nil;

    for t:=Low(FromData) to High(FromData) do
    begin
      tmp:=nil;

      if Assigned(FOnGetData) then
         FOnGetData(FromData[t],tmp);

      if (tmp=nil) and (FData<>nil) then
         tmp:=SearchInData(UnBracket(FromData[t]));

      if tmp=nil then
      begin
        SourceText:=UnParen(FromData[t]);
        if SourceText<>FromData[t] then
        begin
          Nested:=TSQLParser.Create(FData,SourceText);
          try
            Nested.OnGetData:=FOnGetData;
            tmp:=Nested.Calculate(FError);

            // The returned data owns the nested provider and must live as long as the outer provider.
            if tmp<>nil then
               tmpOwnedFrom.Add(tmp);
          finally
            Nested.Free;
          end;
        end
        else
           tmp:=TStore.OriginToData(nil,'',FromData[t],FError);
      end;

      if tmp=nil then
         Exit(False);

      tmpFrom.Add(tmp);
    end;

    result:=True;
  end;

  function CreateSelect(const ASelect:TDataSelect; const Distinct:Boolean):Boolean;
  var t : Integer;
      tmpData : TDataItem;
      tmpExp : TExpression;
      tmpFirst : TDataItem;
      HasAliases : Boolean;
  begin
    ASelect.Distinct:=Distinct;

    tmpFirst:=FirstFrom;
    HasAliases:=False;

    for t:=Low(Expressions) to High(Expressions) do
    begin
      if HasAliases and (Expressions[t]<>'*') and
         (Copy(Expressions[t],Length(Expressions[t])-1,2)<>'.*') then
      begin
        tmpData:=nil;
        tmpExp:=ParseWithAliases(tmpFirst,Expressions[t],ASelect.Items);
        if tmpExp is TDataItemExpression then
        begin
          tmpData:=TDataItemExpression(tmpExp).Data;
          FreeAndNil(tmpExp);
        end;
      end
      else
         tmpData:=DataOf(tmpFirst,Expressions[t],tmpExp);

      if tmpData=nil then
      begin
        if tmpExp=nil then
        begin
          DoError('Data '+Expressions[t]+' not found');
          Exit(False);
        end
        else
           ASelect.Add(tmpExp,True)
      end
      else
         ASelect.Add(tmpData);

      ASelect.Items[High(ASelect.Items)].Name:=Aliases[t];
      HasAliases:=HasAliases or (Aliases[t]<>'');
    end;

    if Length(tmpFrom)>0 then
       tmpData:=tmpFrom[0]
    else
       tmpData:=FData;

    TSQLParser.ParseSort(tmpData,ASelect.SortBy,OrderBy,True,CallDoError,ASelect.Items,True);

    if Where<>'' then
       TDataCursorAccess(ASelect).SetDirectFilter(ParseWhere(tmpData,Where,ASelect.Items));

    if Limit>0 then
       ASelect.Max:=Limit;

    if Offset>0 then
       ASelect.Start:=Offset;

    result:=True;
  end;

  procedure ParseGroups;
  var t : Integer;
  begin
    for t:=Low(Groups) to High(Groups) do
        AddGroupBy(Groups[t]);
  end;

  function TryCreateSelect(const ADistinct:Boolean):TDataSelect;
  begin
    result:=TDataSelect.Create(nil);
    try
      if not CreateSelect(result,ADistinct) then
      begin
        result.Free;
        result:=nil;
      end;
    except
      on Exception do
      begin
        result.Free;  // <-- Avoid memory leak
        raise;
      end;
    end;
  end;

  procedure DoParse;
  var Distinct : Boolean;
  begin
    FError:=ErrorProc;

    Offset:=0;
    Limit:=0;

    tmpSum:=nil;
    tmpFrom:=nil;
    tmpOwnedFrom:=nil;

    SkipDelimiters;

    Optional('select');

    SkipDelimiters;

    Distinct:=Optional('distinct');

    SkipDelimiters;

    Expressions:=GetExpressions;

    if Expressions<>nil then
    begin
      if not ParseAliases then
         Exit;

      ParseText;

      if ParseFrom then
      begin
        try
          TrySummary;
        except
          on Exception do
          begin
            // Avoid memory leak
            tmpSum.Free;
            tmpSum:=nil;

            raise;
          end;
        end;

        if tmpSum=nil then
           result:=TryCreateSelect(Distinct)
        else
        try
          result:=tmpSum;
          ParseGroups;
        except
          on Exception do
          begin
            // Avoid memory leak
            result.Free;

            raise;
          end;
        end;
      end;
    end
    else
      DoError('Missing expression(s)');
  end;

var DataOwner : TSQLDataItemOwner;
    tmp : TDataItem;
    t : Integer;
    OldDecimal,
    OldThousands : Char;
begin
  result:=nil;

  // Numeric Expressions must use "." (dot) as decimal separator, to
  // distinguish ambigous [1,2] as an array of two integers, instead of
  // a 1.2 float number.

  OldDecimal:=FormatSettings.DecimalSeparator;
  OldThousands:=FormatSettings.ThousandSeparator;
  FormatSettings.DecimalSeparator:='.';
  FormatSettings.ThousandSeparator:=#0;
  try
    DoParse;

    if result<>nil then
    begin
      for t:=Low(tmpOwnedFrom) to High(tmpOwnedFrom) do
      begin
        DataOwner:=TSQLDataItemOwner.Create(result);
        DataOwner.Data:=tmpOwnedFrom[t];
        tmpOwnedFrom[t]:=nil;
      end;

      tmpOwnedFrom:=nil;
    end;
  finally
    for tmp in tmpOwnedFrom do
        tmp.Free;

    FormatSettings.DecimalSeparator:=OldDecimal;
    FormatSettings.ThousandSeparator:=OldThousands;
  end;
end;

function GetFilter(const AData:TDataItem; const AFilter:String):TExpression;
begin
  if AFilter='' then
     result:=nil
  else
     result:=TDataFilter.FromString(AData,AFilter);
end;

class function TBISQL.SummaryOf(const AData:TDataItem; const ASummary,AHaving,AFilter: String): TDataItem;

  procedure PrepareSummary(const Summary:TSummary; const Data:TDataItem;
                           const Items : TArray<String>);

    function CreateGroup(const S:String):TGroupBy;
    var tmp : TDataItem;
    begin
      tmp:=Data.Items.Find(S);

      if tmp=nil then
         result:=Summary.AddGroupBy(TDataExpression.FromString(Data,S),True)
      else
         result:=Summary.AddGroupBy(tmp);
    end;

  var S : TArray<String>;
      t : Integer;
      tmpS : String;
      Aggregate : TAggregate;
      tmpPart : TDateTimePart;
      tmp : TDataItem;
  begin
    // Measures
    S:=Items[0].Split([',']);

    if Length(S)=0 then
       Summary.AddMeasure(Data,TAggregate.Count)
    else
    for t:=0 to High(S) do
    begin
      tmpS:=S[t];

      if TSQLParser.FindAggregate(tmpS,Aggregate) then
      begin
        tmp:=Data.Items.Find(tmpS);

        if tmp=nil then
           Summary.AddMeasure(TDataExpression.FromString(Data,tmpS),Aggregate)
        else
           Summary.AddMeasure(tmp,Aggregate);
      end
      else
        raise EBIException.CreateFmt(BIMsg_Summary_WrongAggregate,[tmpS]);
    end;

    // GroupBy
    if Length(Items)>1 then
    begin
      S:=Items[1].Split([',']);

      for t:=0 to High(S) do
      begin
        tmpS:=S[t];

        if TSQLParser.FindGroupByPart(tmpS,tmpPart) then
           CreateGroup(tmpS).DatePart:=tmpPart
        else
           CreateGroup(tmpS);
      end;
    end;
  end;

var tmp: TSummary;
    Items : TArray<String>;
begin
  result:=nil;

  Items:=ASummary.Split([';']);

  if Length(Items)>0 then
  begin
    tmp:=TSummary.Create(nil);
    try
      if AData<>nil then
      begin
        TSummaryAccess(tmp).SetDirectFilter(GetFilter(AData,AFilter));

        if AHaving<>'' then
           tmp.Having.Add(AHaving);

        PrepareSummary(tmp,AData,Items);

        result:=tmp.Calculate;
      end;
    finally
      tmp.Free;
    end;
  end;
end;

class function TBISQL.QueryOf(const AData:TDataItem; const AQuery,AFilter,ADistinct: String): TDataItem;
var tmp : TDataSelect;
    Items : TArray<String>;
    tmpS : String;
begin
  result:=nil;

  Items:=AQuery.Split([',']);

  if Length(Items)>0 then
  begin
    tmp:=TDataSelect.Create(nil);
    try
      if AData<>nil then
      begin
        tmp.Data:=AData;

        TDataCursorAccess(tmp).SetDirectFilter(GetFilter(tmp.Data,AFilter));

        for tmpS in Items do
            tmp.Add(tmp.Data.Items.Find(tmpS));

        tmp.Distinct:=ADistinct<>'';

        result:=tmp.Calculate;
      end;
    finally
      tmp.Free;
    end;
  end;
end;

{ TBISQLFileSource }

function TBISQLSource.Import(const Strings:TStrings):TDataArray;
var SQL : TSQLParser;
begin
  SQL:=TSQLParser.Create(nil,Strings.Text);
  try
    result:=DataArrayFrom(SQL.Calculate);
  finally
    SQL.Free;
  end;
end;

function TBISQLSource.DoImportFile(const FileName: String): TDataArray;
begin
  result:=DataArrayFrom(FromText(TBITextSource.LoadFromFile(FileName)));
end;

class function TBISQLSource.FileFilter: TFileFilters;
begin
  result:=nil;
  result.Add('SQL files','*.sql');
end;

class function TBISQLSource.Supports(const Extension: String): Boolean;
begin
  result:=SameText(Extension,'.SQL');
end;

initialization
  TBIFileImporters.RegisterClass(TBISQLSource);
finalization
  TBIFileImporters.UnRegisterClass(TBISQLSource);
end.
