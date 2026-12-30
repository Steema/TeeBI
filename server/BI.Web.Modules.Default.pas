{*********************************************}
{  TeeBI Software Library                     }
{  A default web "Module"                     }
{  Copyright (c) 2015-2026 by Steema Software }
{  All Rights Reserved                        }
{*********************************************}
unit BI.Web.Modules.Default;

interface

uses
  System.Classes,

  BI.Arrays,
  BI.DataItem, BI.DataSource, BI.Expression, BI.Summary,

  BI.Web.AllData,
  BI.Web.Context,
  BI.Web.Logs,
  BI.Web.Modules;

type
  TDefaultModule=class(TModule)
  private
    class function CalcTotals(const ACursor:TDataCursor;
                              const Aggregate:TAggregate):TDataItem; static;

    class function CursorToText(var ACursor:TDataCursor; const AFormat:String;
                          const GetText:TExportGetText=nil;
                          const ATotals:TDataItem=nil;
                          const APlainTable:Boolean=False):String; static;

    procedure DataLink(const Sender:TBIExport; const AData:TDataItem;
                             const AIndex:TInteger; var Text:String);

    class function GetCSS(const AName:String):String; static;

    class function GetFilter(const AData:TDataItem; const AFilter:String):TExpression; static;

    procedure PrepareCursor(const ACursor:TDataCursor; const AData:TDataItem;
                            const Params:TStrings);

    procedure ProcessData(const AContext: TWebContext;
                          const Format:String;
                          const Params:TStrings);

    procedure ReturnCursor(const AContext:TWebContext;
                           const Params:TStrings;
                           var ACursor:TDataCursor; const AFormat:String;
                           const AURL:String='';
                           const GetText:TExportGetText=nil);

    function ReturnNormal(const AContext:TWebContext;
                           const AParams:TStrings;
                           const AFormat:String;
                           const AData:TDataItem;
                           const ACommand,ATag:String;
                           const FreeData:Boolean=True):Boolean;


    function Root(const AContext: TWebContext):String;

    function TotalsOf(const Params:TStrings; const ACursor:TDataCursor):TDataItem;

  protected
    procedure DoAddHistory(const AContext: TWebContext;
                           const Msec:Int64;
                           const Command:String;
                           const Tag:String='';
                           const Success:Boolean=True);

  public
    Data : TAllData;
    Logs : TWebLogs;

    procedure AllData(const AContext:TWebContext);

    function Get(const AContext: TWebContext):Boolean; override;
    function Post(const AContext: TWebContext):Boolean; override;

    procedure ProcessSingleData(const AData:TDataItem;
                                const AContext: TWebContext;
                                Format:String;
                                const Params:TStrings); overload;

    procedure ProcessSingleData(const AData,AStore:String;
                                const AContext: TWebContext;
                                const Format:String;
                                const Params:TStrings); overload;
  end;

  TDataTree=record
  public
    class function AsJSON(const AData:TDataItem):String; static;
  end;

implementation

uses
  System.Diagnostics, System.SysUtils, System.JSON, System.Generics.Collections,

  {$IFNDEF NOTEECHART}

  {$IFDEF LINUX}
  {$IFDEF FPC}
  {$DEFINE TEECHART}
  {$ENDIF}
  {$ELSE}
  {$DEFINE TEECHART}
  {$ENDIF}

  {$IFDEF TEECHART}
  BI.Web.Common.Chart,
  {$ENDIF}

  {$ENDIF}

  BI.Languages.English, BI.Info, BI.UI, BI.Query,
  BI.Persist, BI.Expressions, BI.SQL, BI.Html, BI.Web.Html, BI.Web.Drill, BI.Web.Dimensions, BI.Drill;

{ TDefaultModule }

function TDefaultModule.Get(const AContext: TWebContext):Boolean;
var Def : String;
    Params : TStrings;
    T1 : TStopWatch;
begin
  T1:=TStopWatch.StartNew;

  Params:=AContext.Params;

  Def:=Params.Values['def'];

  if Def<>'' then
  begin
    AContext.ContentText:=Data.GetDefinition(Def);
    DoAddHistory(AContext,T1.ElapsedMilliseconds,'definition',Def);
  end
  else
    ProcessData(AContext,Params.Values['format'],Params);

  result:=True;
end;

procedure TDefaultModule.DoAddHistory(const AContext: TWebContext;
                                           const Msec:Int64;
                                           const Command:String;
                                           const Tag:String='';
                                           const Success:Boolean=True);
var tmpSize : Int64;
begin
  tmpSize:=AContext.ResponseSize;

  Logs.Enter;
  try
    Logs.AddHistory(AContext,Command,Tag,Success,Msec,tmpSize);

    // Pending: Delayed "idle" mechanism to persist logs after some time interval
    if Logs.Persist then
       Logs.TrySave;
  finally
    Logs.Leave;
  end;
end;

function CheckZip(const AStream:TStream; const Params:TStrings):TStream;
begin
  AStream.Position:=0;

  if Params.Values['zip']<>'' then
     result:=TStore.ZipStream(AStream)
  else
     result:=AStream;
end;

function CursorToBothStream(const ACursor:TDataCursor; const AParams:TStrings):TStream;
begin
  if ACursor.Data=nil then
     result:=nil
  else
  begin
    result:=TMemoryStream.Create;
    TDataItemPersistence.Save(ACursor.Data,result); // <-- info+data
    result:=CheckZip(result,AParams);
  end;
end;

procedure ReturnDataInfo(const AContext:TWebContext; const AData:TDataItem);
var Sizes : TDataInfo.TDataSizes;
begin
  Sizes:=TDataInfo.Sizes(AData);
  AContext.ContentType:='text/html; charset=utf-8';
  AContext.ContentText:=
    ' Tables  : '+TCommonUI.ThousandsToString(Sizes.Tables)+'<br>'+
    ' Columns : '+TCommonUI.ThousandsToString(Sizes.Columns)+'<br>'+
    ' Rows    : '+TCommonUI.ThousandsToString(Sizes.Rows)+'<br>'+
    ' Cells   : '+TCommonUI.ThousandsToString(Sizes.Cells)+'<br>';
end;

procedure ReturnFieldValues(const AContext:TWebContext; const AData:TDataItem);
var Values : TJSONArray;
    Field : TDataItem;
    Row : TInteger;
begin
  Field:=nil;
  if AData.AsTable then
  begin
    if AData.Items.Count=1 then
       Field:=AData.Items[0];
  end
  else
  if AData.Kind<>dkUnknown then
     Field:=AData;

  Values:=TJSONArray.Create;
  try
    if Field<>nil then
       for Row:=0 to Field.Count-1 do
           if not Field.Missing[Row] then
              Values.Add(Field.DataToString(Row));

    AContext.ContentType:='application/json; charset=utf-8';
    AContext.ContentText:=Values.ToJSON;
  finally
    Values.Free;
  end;
end;

function TDefaultModule.ReturnNormal(const AContext:TWebContext;
                                     const AParams:TStrings;
                                     const AFormat:String;
                                     const AData:TDataItem;
                                     const ACommand,ATag:String;
                                     const FreeData:Boolean=True):Boolean;
var Cursor : TDataCursor;
begin
  Cursor:=TDataCursor.Create(nil);
  try
    PrepareCursor(Cursor,AData,AParams);

    result:=Cursor.Data<>nil;

    if result then
    try
      if SameText(AFormat,'values') then
         ReturnFieldValues(AContext,Cursor.Data)
      else
      if SameText(AFormat,'info') then
         ReturnDataInfo(AContext,Cursor.Data)
      else
      if AFormat='' then
         AContext.ResponseStream:=CursorToBothStream(Cursor,AParams)
      else
         ReturnCursor(AContext,AParams,Cursor,AFormat);
    finally
      if FreeData then
         Cursor.Data.Free;
    end;
  finally
    Cursor.Free;
  end;
end;

procedure SetContentType(const AContext:TWebContext; const AFormat:String);
begin
  if AFormat<>'' then
     if AContext.ContentType='' then
     begin
       if SameText(AFormat,'table') or SameText(AFormat,'.HTM') or SameText(AFormat,'.HTML') or SameText(AFormat,'.HTML5')  then
          AContext.ContentType:='text/html'
       else
       if SameText(AFormat,'.MD') then
          AContext.ContentType:='text/markdown; charset=utf-8'
       else
       if SameText(AFormat,'.CSV') then
          AContext.ContentType:='text/plain'
       else
       if SameText(AFormat,'.JSON') then
          AContext.ContentType:='application/json; charset=utf-8'
       else
          AContext.ContentType:='application/'+LowerCase(Copy(AFormat,2,Length(AFormat)));
     end;
end;

type
  TJsonItem=record
  public
    Field : String;
    Path : String;
    DateFormat : String; // Year, Month...
    Distinct : Boolean;
    Ascending : String;  // ascending, descending
    GroupDirection : String;
    HistogramBins : Integer;
    Alias,Separator:String;
    Percentile:Double;
    IncludeNulls:Boolean;
    Title : String;
    Operation : String; // Count, Sum...
    // CaseSensitive : Boolean

    function FullField:String;
    function PathAndField:String; inline;
  end;

  TJsonItems=Array of TJsonItem;

  TWebQueryAccess=class(TBIQuery);
  TWebSummaryAccess=class(TSummary);

function TJsonItem.PathAndField: string;
begin
  result:=Path+Field;
end;

function TJsonItem.FullField: string;
begin
  result:=PathAndField;

  if DateFormat<>'' then
     result:=DateFormat+'('+result+')';

  if SameText(Operation,'percentile') then
     result:='Percentile('+result+', '+FloatToStr(Percentile,TFormatSettings.Invariant)+')'
  else if SameText(Operation,'groupconcat') then
     result:='GROUP_CONCAT('+result+', '+QuotedStr(Separator)+')'
  else if Operation<>'' then
     result:=Operation+'('+result+')';
end;

procedure TDefaultModule.ProcessSingleData(const AData:TDataItem;
                                         const AContext: TWebContext;
                                         Format:String;
                                         const Params:TStrings);

  function FixQuotes(const S:String):String;
  begin
    if Pos(' ',S)>0 then
       result:='"'+S+'"'
    else
       result:=S;
  end;

  function ParseItems(var AData:TDataItem; const AJsonStr: string; const IsMeasure:Boolean):TJsonItems;
  var
    LJsonValue: TJSONValue;
    LJsonArray, LPathArray: TJSONArray;
    LItem: TJSONObject;
    tmp : String;
    L, I: Integer;
  begin
    result:=nil;
    L:=0;

    LJsonValue := TJSONObject.ParseJSONValue(AJsonStr);
    try
      if LJsonValue is TJSONArray then
      begin
        LJsonArray := TJSONArray(LJsonValue);

        for var LElement in LJsonArray do
        begin
          LItem := LElement as TJSONObject;

          SetLength(result,L+1);

          result[L].Field:=LItem.GetValue<string>('field');

          if LItem.TryGetValue<Integer>('bins',result[L].HistogramBins) then
             if (result[L].HistogramBins<1) or (result[L].HistogramBins>1000) then
                result[L].HistogramBins:=0;
          LItem.TryGetValue<string>('title',result[L].Title);
          result[L].Alias:=LItem.GetValue<string>('alias','');
          result[L].IncludeNulls:=LItem.GetValue<Boolean>('includeNulls',True);
          result[L].Percentile:=LItem.GetValue<Double>('percentile',90);
          result[L].Separator:=LItem.GetValue<string>('separator',',');
          if not ((result[L].Percentile>=0) and (result[L].Percentile<=100)) or
             (Length(result[L].Separator)>64) then
             raise EArgumentException.Create('Invalid aggregate parameter');

          if LItem.TryGetValue<string>('distinct',tmp) then
             if tmp<>'' then
                result[L].Distinct:=SameText(tmp,'true');

          if LItem.TryGetValue<string>('direction',tmp) then
             if tmp<>'' then
                result[L].Ascending:=tmp;

          if not LItem.TryGetValue<string>('direccio',result[L].GroupDirection) then
             result[L].GroupDirection:=result[L].Ascending;

          result[L].Path:='';

          LPathArray := LItem.GetValue<TJSONArray>('path');

          if LPathArray.Count>1 then
          begin
            if SameText(AData.Name,LPathArray.Items[0].Value) then
               for I := 1 to LPathArray.Count - 2 do
               begin
                 tmp:=FixQuotes(LPathArray.Items[I].Value);

                 if IsMeasure then
                 begin
                   if AData<>nil then
                      AData:=AData.Item[tmp];
                 end
                 else
                   result[L].Path:=tmp+'.'+result[L].Path;
               end;
          end;

          if LItem.TryGetValue<string>('dateFormat',tmp) then
             if tmp<>'' then
                result[L].DateFormat:=tmp;

          if LItem.TryGetValue<string>('operation',tmp) then
             if tmp<>'' then
                result[L].Operation:=tmp;

          Inc(L);
        end;
      end;
    finally
      LJsonValue.Free;
    end;
  end;

var T1 : TStopwatch;

  procedure AddHistory(const ATag,AText:String; const AResult:Boolean);
  begin
    DoAddHistory(AContext,T1.ElapsedMilliseconds,ATag,AText,AResult);
  end;

  procedure ReturnSummary(const AData:TDataItem; const ASummary:String);
  var tmpSum : TDataItem;
  begin
    tmpSum:=TBISQL.SummaryOf(AData,ASummary,Params.Values['having'],Params.Values['summaryfilter']);

    //TrySort(tmp,tmpSum);

    AddHistory('summary',ASummary,ReturnNormal(AContext,Params,Format,tmpSum,'summary',ASummary));
 end;

  procedure ReturnQuery(const AData:TDataItem; const AQuery:String);
  var tmpQuery : TDataItem;
  begin
    tmpQuery:=TBISQL.QueryOf(AData,AQuery,Params.Values['filter'],Params.Values['distinct']);

    //TrySort(tmp,tmpQuery);

    AddHistory('query',AQuery,ReturnNormal(AContext,Params,Format,tmpQuery,'query',AQuery));
  end;

  procedure ReturnSQL(const ASQL:String);
  begin
    AddHistory('sql',ASQL,ReturnNormal(AContext,Params,Format,TBISQL.From(AData,ASQL),'sql',ASQL));
  end;

  function DoReturnData(const AData:TDataItem):String;
  var tmpZip : Boolean;
      Cursor : TDataCursor;
  begin
    result:='data';
    tmpZip:=Params.Values['zip']<>'';

    Cursor:=TDataCursor.Create(nil);
    try
      if Params.Values['info']<>'' then
      begin
        PrepareCursor(Cursor,TDataInfo.Create(AData),Params);
        result:='info';
      end
      else
        PrepareCursor(Cursor,AData,Params);

      if Format='' then
      begin
        if Params.Values['both']<>'' then
           result:='both';

        if (result='info') or (result='both') then
           AContext.ResponseStream:=CursorToBothStream(Cursor,Params)
        else
        begin
          if Params.Values['meta']<>'' then
          begin
            result:='meta';
            AContext.ResponseStream:=Data.MetaStream(Cursor.Data,tmpZip);
          end
          else
            AContext.ResponseStream:=Data.DataStream(Cursor,tmpZip);
        end;
      end
      else
        ReturnCursor(AContext,Params,Cursor,Format,'',DataLink);
    finally
      Cursor.Free;
    end;
  end;

  procedure ReturnData;
  var tmpData,
      tmpCommand : String;
  begin
    if SameText(Format,'info') then
    begin
      ReturnDataInfo(AContext,AData);
      AddHistory('info','',AData<>nil);
      Exit;
    end;

    if AData=nil then
    begin
      tmpCommand:='data';
      tmpData:='';
    end
    else
    begin
      tmpCommand:=DoReturnData(AData);
      tmpData:=AData.Name;
    end;

    AddHistory(tmpCommand,tmpData,AData<>nil);
  end;

  procedure ReturnTree(const ATree:String);
  begin
    AContext.ContentText:=TDataTree.AsJSON(AData);
  end;

  function IsQueryEx:Boolean;
  var Rows, //Cols,
      Measures : TJsonItems;

      function FiltersSQL:String;
      var JsonValue : TJSONValue;
          JsonArray, PathArray : TJSONArray;
          JsonItem : TJSONObject;
          FieldName, Operand, Logic, Comparator, Segment : String;
          I : Integer;

        function QuotedValue(const AValue,AComparator:String):String;
        var Value : String;
        begin
          Value:=AValue;

          if Value.StartsWith('@') then
             Value:=Params.Values[Copy(Value,2,Length(Value))];

          Value:=StringReplace(Value,'''','''''',[rfReplaceAll]);

          if SameText(AComparator,'starts_with') or SameText(AComparator,'ends_with') or
             SameText(AComparator,'contains') then
          begin
            // Only the wildcards added by the comparator have pattern semantics.
            Value:=Value.Replace('!','!!').Replace('%','!%').Replace('_','!_');

            if not SameText(AComparator,'starts_with') then
               Value:='%'+Value;

            if not SameText(AComparator,'ends_with') then
               Value:=Value+'%';

            result:=''''+Value+''' escape ''!''';
          end
          else
            result:=''''+Value+'''';
        end;

      begin
        result:='';
        JsonValue:=TJSONObject.ParseJSONValue(Params.Values['filters']);
        try
          if JsonValue is TJSONArray then
          begin
            JsonArray:=TJSONArray(JsonValue);

            for var Element in JsonArray do
            begin
              JsonItem:=Element as TJSONObject;
              FieldName:='';
              PathArray:=JsonItem.GetValue<TJSONArray>('path');

              if PathArray<>nil then
                 for I:=1 to PathArray.Count-2 do
                 begin
                   Segment:=FixQuotes(PathArray.Items[I].Value);

                   if FieldName<>'' then
                      FieldName:=FieldName+'.';

                   FieldName:=FieldName+Segment;
                 end;

              if FieldName<>'' then
                 FieldName:=FieldName+'.';

              FieldName:=FieldName+FixQuotes(JsonItem.GetValue<string>('field'));
              Operand:=JsonItem.GetValue<string>('operand');

              if result<>'' then
              begin
                if not JsonItem.TryGetValue<string>('logic',Logic) then
                   Logic:='and';

                result:=result+' '+Logic+' ';
              end;

              if not JsonItem.TryGetValue<string>('comparator',Comparator) then
                 Comparator:='equal';

              Operand:=QuotedValue(Operand,Comparator);

              if SameText(Comparator,'starts_with') or SameText(Comparator,'ends_with') or
                 SameText(Comparator,'contains') then
                 Comparator:='like'
              else
              if SameText(Comparator,'not_equal') then
                 Comparator:='<>'
              else
              if SameText(Comparator,'greater') then
                 Comparator:='>'
              else
              if SameText(Comparator,'greater_equal') then
                 Comparator:='>='
              else
              if SameText(Comparator,'less') then
                 Comparator:='<'
              else
              if SameText(Comparator,'less_equal') then
                 Comparator:='<='
              else
                 Comparator:='=';

              result:=result+FieldName+' '+Comparator+' '+Operand;
            end;
          end;
        finally
          JsonValue.Free;
        end;
      end;

      function SQL:String;
      var t : Integer;
          tmp : TJsonItems;
          tmpData : TDataItem;
          tmpFilters : String;
      begin
        result:='';

        for t:=0 to High(Measures) do
        begin
          if result<>'' then
             result:=result+', ';

          result:=result+Measures[t].FullField;
        end;

        for t:=0 to High(Rows) do
        begin
          if (t=0) and (Measures<>nil) then
             result:=result+' group by '
          else
          if (t>0) then
             result:=result+', ';

          if (Measures=nil) and Rows[t].Distinct then
             result:=result+' distinct ';

          result:=result+Rows[t].FullField;
        end;

        tmpFilters:=FiltersSQL;

        if tmpFilters<>'' then
           result:=result+' where '+tmpFilters;

        tmpData:=AData;

        tmp:=ParseItems(tmpData,Params.Values['order'],False);

        if tmp<>nil then
        begin
          result:=result+' sort by ';

          for t:=0 to High(tmp) do
          begin
            if t>0 then
               result:=result+', ';

            result:=result+tmp[t].PathAndField+' '+tmp[t].Ascending;
          end;
        end;
      end;

    function CalculateWithTitles(const AQuery:TBIQuery):TDataItem; forward;

    function AdvancedResult(const Q:TBIQuery):TDataItem;
    var Options:TJSONObject;
        Calculated:TJSONArray;
        Entry:TJSONValue;
        Condition,SortName,Name,Formula:String;
        Sort:TSortItems;
        Column:TDataItem;
        I,Offset,Limit:Integer;
    begin
      var Value:=TJSONObject.ParseJSONValue(Params.Values['advanced']);
      try
        if not (Value is TJSONObject) then raise EArgumentException.Create('Invalid query options');
        Options:=TJSONObject(Value);
        Offset:=Options.GetValue<Integer>('startRow',0);
        Limit:=Options.GetValue<Integer>('maxRows',0);
        if (Offset<0) or (Limit<0) then raise EArgumentException.Create('Invalid page');
        Condition:=Options.GetValue<string>('having','');
        SortName:=Options.GetValue<string>('sort','');
        Calculated:=Options.GetValue('calculated') as TJSONArray;

        if (Condition<>'') or (SortName<>'') or ((Calculated<>nil) and (Calculated.Count>0)) then
        begin
          if Measures=nil then raise EArgumentException.Create('A measure is required');
          for I:=0 to High(Rows) do
            if Q.Dimensions[I].Style=TDimensionStyle.Column then
               raise EArgumentException.Create('Result expressions require row groups');
          if Calculated<>nil then
            for Entry in Calculated do
            begin
              Name:=Entry.GetValue<string>('name');
              Formula:=Entry.GetValue<string>('expression');
              if not IsValidIdent(Name) or (Length(Formula)>1024) then
                 raise EArgumentException.Create('Invalid calculated measure');
              Q.Calculated.Add(Name,Formula);
            end;
          if Condition<>'' then Q.Having.Add(Condition);
        end
        else
        begin
          Q.StartRow:=Offset;
          Q.MaxRows:=Limit;
          Exit(CalculateWithTitles(Q));
        end;

        result:=Q.Calculate;
        try
          if SortName<>'' then
          begin
            Column:=result.Items.Find(SortName);
            if Column=nil then raise EArgumentException.Create('Unknown sort column');
            Sort.Add(Column,not Options.GetValue<Boolean>('descending',False));
            Sort.SortData(result);
          end;
          if Offset>=result.Count then result.Resize(0)
          else if Offset>0 then result.Delete(0,Offset);
          if (Limit>0) and (Limit<result.Count) then result.Resize(Limit);
          // Display titles must not change the identifiers used by formulas.
          for I:=0 to High(Rows) do
            if Rows[I].Title<>'' then result.Items[I].Name:=Rows[I].Title;
          for I:=0 to High(Measures) do
            if Measures[I].Title<>'' then result.Items[Length(Rows)+I].Name:=Measures[I].Title;
        except
          result.Free;
          raise;
        end;
      finally
        Value.Free;
      end;
    end;

    function CalculateWithTitles(const AQuery:TBIQuery):TDataItem;

      function HasTitles(const AItems:TJsonItems):Boolean;
      var Item : TJsonItem;
      begin
        for Item in AItems do
            if Item.Title<>'' then
               Exit(True);

        result:=False;
      end;

      procedure SetPivotGroupTitles(const AGroup:TDataItem; const AGroups:TGroupBys;
                                    const AIndex:Integer);
      var Item : TDataItem;
      begin
        if AGroups[AIndex].Name<>'' then
           AGroup.Name:=AGroups[AIndex].Name;

        if AIndex<High(AGroups) then
           for Item in AGroup.Items.AsArray do
               if Item.Items.Count>0 then
                  SetPivotGroupTitles(Item.Items[0],AGroups,AIndex+1);
      end;

    var Provider : TDataProvider;
        Summary : TSummary;
        Selection : TDataSelect;
        Groups : TGroupBys;
        Index : Integer;
    begin
      if not (HasTitles(Rows) or HasTitles(Measures)) then
         Exit(AQuery.Calculate);

      Provider:=TWebQueryAccess(AQuery).CreateProvider;
      try
        if Provider is TSummary then
        begin
          Summary:=TSummary(Provider);

          for Index:=0 to High(Rows) do
              if Rows[Index].Title<>'' then
                 Summary.By[Index].Name:=Rows[Index].Title;

          for Index:=0 to High(Measures) do
              if Measures[Index].Title<>'' then
                 Summary.Measures[Index].Name:=Measures[Index].Title;

          result:=Summary.Calculate;
          try
            Groups:=TWebSummaryAccess(Summary).ByCols;
            if Length(Groups)>0 then
               for Index:=0 to Summary.Measures.Count-1 do
                   if (Summary.Measures[Index].DestData<>nil) and
                      (Summary.Measures[Index].DestData.Items.Count>0) then
                      SetPivotGroupTitles(Summary.Measures[Index].DestData.Items[0],Groups,0);
          except
            result.Free;
            raise;
          end;
        end
        else
        if Provider is TDataSelect then
        begin
          Selection:=TDataSelect(Provider);

          for Index:=0 to High(Rows) do
              if Rows[Index].Title<>'' then
                 Selection.Items[Index].Name:=Rows[Index].Title;

          result:=Selection.Calculate;
        end
        else
          result:=TDataItem.Create;
      finally
        Provider.Free;
      end;
    end;

    procedure ReturnDimensions(const Q:TBIQuery);
    var Cursor:TDimensionCursor;
        I:Integer;
    begin
      Cursor:=TDimensionCursor.Create(nil);
      try
        if Cursor.PrepareDrill(Q,Params,AContext) then
        begin
          if Params.Values['dimpath']='' then
            for I:=0 to High(Rows) do
              if Rows[I].Title<>'' then Cursor.Data.Items[I].Name:=Rows[I].Title;
          for I:=0 to High(Measures) do
            if (Measures[I].Title<>'') and (Length(Rows)+I<Cursor.Data.Items.Count) then
              Cursor.Data.Items[Length(Rows)+I].Name:=Measures[I].Title;
          PrepareCursor(Cursor,Cursor.Data,Params);
          if SameText(Format,'info') then ReturnDataInfo(AContext,Cursor.Data)
          else if SameText(Format,'values') then ReturnFieldValues(AContext,Cursor.Data)
          else ReturnCursor(AContext,Params,TDataCursor(Cursor),Format);
        end;
        AddHistory('queryEx',SQL,True);
      finally
        Cursor.Free;
      end;
    end;

  var tmpBI : TBIQuery;
      tmpData : TDataItem;
  begin
    tmpData:=AData;

    Rows:=ParseItems(tmpData,Params.Values['rows'],False);
    //Cols:=ParseItems(tmpData,Params.Values['columns'],False);
    Measures:=ParseItems(tmpData,Params.Values['measures'],True);

    if Measures=nil then
       for var GroupIndex:=0 to High(Rows) do
           if Rows[GroupIndex].HistogramBins>0 then
           begin
             SetLength(Measures,1);
             Measures[0]:=Rows[GroupIndex];
             Measures[0].Title:='';
             Measures[0].Operation:='count';
             Break;
           end;

    result:=(Rows<>nil) {or (Cols<>nil)} or (Measures<>nil);

    if result then
    begin
      tmpBI:=TBIQuery.Create(nil);
      try
        tmpBI.Parse(tmpData,SQL);
        for var I:=0 to High(Measures) do
          tmpBI.Measures[I].Alias:=Measures[I].Alias;
        for var I:=0 to High(Rows) do
        begin
          tmpBI.Dimensions[I].Alias:=Rows[I].Alias;
          tmpBI.Dimensions[I].IncludeNulls:=Rows[I].IncludeNulls;
        end;

        if Measures<>nil then
           for var GroupIndex:=0 to High(Rows) do
           begin
             var Dimension:=tmpBI.Dimensions[GroupIndex];

             if SameText(Rows[GroupIndex].GroupDirection,'vertical') then
                Dimension.Style:=TDimensionStyle.Row
             else
             if SameText(Rows[GroupIndex].GroupDirection,'horizontal') then
                Dimension.Style:=TDimensionStyle.Column;

             if Rows[GroupIndex].HistogramBins>0 then
             begin
               var Field:=Dimension.RealData;
               if (Field<>nil) and Field.Kind.IsNumeric then
               begin
                 Dimension.Histogram.NumBins:=Rows[GroupIndex].HistogramBins;
                 Dimension.Histogram.Active:=True;
               end;
             end;
           end;

        tmpBI.RemoveMissing.Rows:=Params.Values['filters']<>'';
        tmpBI.RemoveMissing.Columns:=Params.Values['filters']<>'';

        if Params.Values['calendarpath']<>'' then
        begin
          var Parts:=Params.Values['calendarpath'].Split(['/']);
          if Length(Parts)>3 then raise EArgumentException.Create('Invalid calendar path');
          var Calendar:TArray<Integer>;
          SetLength(Calendar,Length(Parts));
          for var I:=0 to High(Parts) do Calendar[I]:=StrToInt(Parts[I]);
          TBIDrill.ApplyCalendarPath(tmpBI,Calendar);
        end;

        if Params.Values['advanced']<>'' then
          AddHistory('queryEx',SQL,ReturnNormal(AContext,Params,Format,AdvancedResult(tmpBI),'queryEx',SQL))
        else if (Format<>'') and (SameText(Format,'.auto') or SameText(Format,'.svg') or
           (Params.Values['dimpath']<>'') or (Params.Values['dimpick']<>'')) and
           TDimensionCursor.Supports(tmpBI,Params) then
           ReturnDimensions(tmpBI)
        else
          AddHistory('queryEx',SQL,ReturnNormal(AContext,Params,Format,CalculateWithTitles(tmpBI),'queryEx',SQL));
      finally
        tmpBI.Free;
      end;
    end;
  end;

var Summary,
    Query,
    SQL,
    Tree : String;
begin
  T1:=TStopwatch.StartNew;

  if TWebDrill.Respond(AData,Params,AContext) then Exit;

  Summary:=Params.Values['summary'];

  if Summary<>'' then
     ReturnSummary(AData,Summary)
  else
  begin
    Query:=Params.Values['query'];

    if Query<>'' then
       ReturnQuery(AData,Query)
    else
    begin
      SQL:=Trim(Params.Values['sql']);

      if SQL<>'' then
         ReturnSQL(SQL)
      else
      begin
        Tree:=Trim(Params.Values['tree']);

        if Tree<>'' then
        begin
          ReturnTree(Tree);
          Format:='.json';
        end
        else
        if not IsQueryEx then
           ReturnData;
      end;
    end;
  end;

  SetContentType(AContext,Format);
end;

procedure TDefaultModule.ProcessSingleData(const AData,AStore:String;
                                const AContext: TWebContext;
                                const Format:String;
                                const Params:TStrings);
var tmpStore : String;
    tmp : TDataItem;
begin
  if AStore='' then
     tmpStore:=TStore.DefaultName
  else
     tmpStore:=AStore;

  if AData='' then
     tmp:=Data.AllData(tmpStore)
  else
     tmp:=Data.Find(AData,tmpStore);

  ProcessSingleData(tmp,AContext,Format,Params);
end;

function TDefaultModule.Root(const AContext: TWebContext):String;
begin
  if Data=nil then
     result:=''
  else
     result:='Welcome to TeeBI'+TBIHtmlHelper.Return+TBIHtmlHelper.Return+
                   TBIHtmlHelper.InitForm+
                   'Choose data:'+
                   TBIHtmlHelper.Combo('data',Data.GetDataArray,nil)+TBIHtmlHelper.Return+
                   TBIHtmlHelper.FinishForm('getdata')+
                   TBIHtmlHelper.Link('All Data','?data&format=.htm')+TBIHtmlHelper.Return+
                   TBIHtmlHelper.Link('History','?history=yes&format=.htm&max=10000')
end;

procedure TDefaultModule.ProcessData(const AContext: TWebContext;
                                     const Format:String;
                                     const Params:TStrings);
  procedure ReturnHistory;
  begin
    ReturnNormal(AContext,Params,Format,
                 Logs.History,'history','',False);
  end;

  procedure ReturnAllData;
  var T1 : TStopwatch;
  begin
    T1:=TStopwatch.StartNew;

    if (Params.IndexOf('data')<>-1) or (Params.IndexOf('data=')<>-1) then
    begin
      AContext.ContentText:=Data.GetData;
      DoAddHistory(AContext,T1.ElapsedMilliseconds,'data');
    end
    else
    begin
      AContext.ContentText:=Root(AContext);
      DoAddHistory(AContext,T1.ElapsedMilliseconds,'UI','/');
    end;
  end;

var tmpS : String;
begin
  if Params.Values['history']<>'' then
     ReturnHistory
  else
  begin
    tmpS:=Params.Values['data'];

    if tmpS='' then
       ReturnAllData
    else
       ProcessSingleData(tmpS,'',AContext,Format,Params);
  end;

  SetContentType(AContext,Format);
end;

function TDefaultModule.Post(const AContext: TWebContext):Boolean;
var tmpS : String;
    tmpFormat : String;
    Cursor : TDataCursor;
    tmpData : TDataItem;
    T1 : TStopWatch;
begin
  tmpS:=AContext.Params.Values['data'];

  result:=tmpS<>'';

  if result then
  begin
    T1:=TStopWatch.StartNew;

    tmpData:=Data.Find(tmpS);

    if (not tmpData.AsTable) and (tmpData.Kind=TDataKind.dkUnknown) then
    begin
      AContext.ContentText:=
         'Data: '+tmpData.Name+TBIHtmlHelper.Return+TBIHtmlHelper.InitForm+
         'Items: '+TBIHtmlHelper.Combo('data',Data.GetData(tmpData.Items),
                  Data.GetDataOrigins(tmpData.Items))+TBIHtmlHelper.Return+
         TBIHtmlHelper.FinishForm('getdata');
    end
    else
    begin
      Cursor:=TDataCursor.Create(nil);
      try
        PrepareCursor(Cursor,tmpData,AContext.Params);

        tmpFormat:=AContext.Params.Values['format'];

        if tmpFormat='' then
           tmpFormat:='.htm';

        ReturnCursor(AContext,AContext.Params,Cursor,tmpFormat,'?data='+tmpS+'&format=.htm',DataLink);

        if (AContext.ResponseStream=nil) or (AContext.ResponseStream.Size=0) then
           AContext.ContentText:=
              'Data: '+Cursor.Data.Name+TBIHtmlHelper.Return+TBIHtmlHelper.Return+
              AContext.ContentText;
      finally
        Cursor.Free;
      end;
    end;

    DoAddHistory(AContext,T1.ElapsedMilliseconds,'post',tmpS,True);
  end;
end;

type
  TRowAsTextExpression=class(TTextExpression)
  private
    Cursor : TDataCursor;
  public
    function Value:TData; override;
  end;

  TDataCursorAccess=class(TDataCursor);
  TDataHopsAccess=class(TDataHops);

// Pending: return all items as string, to perform search "contains"
function TRowAsTextExpression.Value:TData;
var tmp : TInteger;
    Item : TDataItem;
begin
  result:='';

  if Cursor<>nil then
  begin
    tmp:=TDataCursorAccess(Cursor).Current;

    for Item in Cursor.Data.Items.AsArray do
        result:=result+' '+Item.DataToString(tmp);
  end;
end;

procedure TDefaultModule.PrepareCursor(const ACursor:TDataCursor;
                                       const AData:TDataItem;
                                       const Params:TStrings);

  procedure PrepareSearch;
  var Search : String;
      tmp : TRowAsTextExpression;
  begin
    Search:=Params.Values['search'];

    if (Search<>'') and (ACursor.Filter=nil) then
    begin
      tmp:=TRowAsTextExpression.Create('');
      tmp.Cursor:=ACursor;

      ACursor.Filter:=TTextLogicalExpression.Create(tmp,TTextLogicalOperand.Contains,TTextExpression.Create(Search));
    end;
  end;

  procedure TryParseSort;
  var tmpSort : String;
      tmp : TTextArray;
  begin
    tmpSort:=Trim(Params.Values['sort']);

    if tmpSort<>'' then
    begin
      SetLength(tmp,1);
      tmp[0]:=tmpSort;

      TSQLParser.ParseSort(AData,ACursor.SortBy,tmp);
    end;
  end;

var Start,
    Max : String;
begin
  ACursor.Data:=AData;

  if ACursor.Data<>nil then
  begin
    ACursor.GuessItems(Params.Values['items']);
    TDataCursorAccess(ACursor).SetDirectFilter(GetFilter(ACursor.Data,Params.Values['filter']));

    Start:=Params.Values['start'];

    if Start='' then
       ACursor.Start:=0
    else
       ACursor.Start:=StrToInt(Start);

    Max:=Params.Values['max'];

    if Max='' then
       ACursor.Max:=100
    else
       ACursor.Max:=StrToInt(Max);

    TryParseSort;

    PrepareSearch;
  end;
end;

class function TDefaultModule.GetCSS(const AName:String):String;
begin
  if (AName='') or SameText(AName,'pure') then
     result:=THTMLHelper.PureCSS+TCommonUI.CRLF+
             '<meta name="viewport" content="width=device-width, initial-scale=1">'+TCommonUI.CRLF
  else
     result:='';
end;

function DeleteParam(const AURL,AParam:String):String;
var i, i2 : Integer;
begin
  result:=AURL;

  i:=Pos('&FORMAT=',UpperCase(result));

  if i>0 then
  begin
    Delete(result,i,8);
    i2:=Pos('&',Copy(result,i,Length(result)));

    if i2>0 then
       Delete(result,i,i2-i)
    else
       Delete(result,i,Length(result));
  end;
end;

procedure TDefaultModule.ReturnCursor(const AContext: TWebContext;
                    const Params:TStrings;
                    var ACursor:TDataCursor; const AFormat:String;
                    const AURL:String;
                    const GetText:TExportGetText);

  function URLFromParams(const Skip:String):String;
  var t : Integer;
      tmp : String;
  begin
    result:='';

    for t:=0 to Params.Count-1 do
    begin
      tmp:=Params.Names[t];

      if tmp='' then
         tmp:=Params[t];

      if not SameText(tmp,Skip) then
      begin
        if result<>'' then
           result:=result+'&';

        result:=result+tmp+'='+Params.Values[tmp];
      end;
    end;

    result:='?'+TBIHtmlHelper.Escape(result);
  end;

  function GetSearchCode(const ASearch:String):String;

    function MakeURL:String;
    begin
      if AURL='' then
         result:=URLFromParams('search')
      else
         result:=DeleteParam(AURL,'search');

      //result:=result+'&search="'+TBIHtmlHelper.Escape(ASearch)+'"';
    end;

  var tmp : String;
  begin
    tmp:='location.href='''+MakeURL+''+'&search=''+document.getElementById(''search'').value';

    result:='<input type="text" id="search" style="margin-left: 20px;" name="search" value="'+
            ASearch+'" placeholder="(type to search)" onkeydown="if (event.keyCode == 13) document.getElementById(''btnsearch'').click()"/>'+
            '<input type="submit" id="btnsearch" onclick="'+tmp+';" value="Search"/>';
  end;

  // From: http://schier.co/blog/2014/10/23/creating-a-pure-css-dropdown-using-the-hover-selector.html
  function GetExportCode:String;

    function MakeURL(const AFormat:String):String;
    begin
      if AURL='' then
         result:=URLFromParams('format')
      else
         result:=DeleteParam(AURL,'format');

      result:=result+'&format=.'+LowerCase(AFormat);

      result:=TBIHtmlHelper.Escape(result);
    end;

  var tmp : TBIExportClass;
      tmpS : String;
      tmpFilters : TFileFilters;
  begin
    result:='<style>.dropdown { position: relative; display: inline-block; z-index: 9999; }'+
      '.dropdown .dropdown-menu { position: absolute; top: 100%; display: none; margin: 0; list-style: none; width: 120%; padding: 0; }'+
      '.dropdown:hover .dropdown-menu { display: block; }'+
      '.dropdown button { background: #2362FF; color: #FFFFFF; border: none; margin: 0; padding: 0.4em 0.8em; font-size: 1em; }'+
      '.dropdown-wide button { min-width: 13em; }'+
      '.dropdown a { display: block; padding: 0.2em 0.8em; text-decoration: none; background: #CCCCCC; color: #333333; }'+
      '.dropdown a:hover { background: #BBBBBB; }</style>'+
      '<div class="dropdown"><button>'+BIMsg_Export+'</button><ul class="dropdown-menu">';

      for tmp in TBIExporters.Items do
      begin
        tmpFilters:=tmp.FileFilter;

        if tmpFilters<>nil then
        begin
          tmpS:=tmpFilters[0].FirstExtension;
          result:=result+'<li><a href="#" onclick="location.href='''+MakeURL(tmpS)+''';">'+UpperCase(tmpS)+'</a></li>';
        end;
      end;

      result:=result+'</ul></div>';
  end;

  function ExportHTMLHeader(out ANavigator:String):String;
  var tmpButton,
      tmpButtonDisabled,

      tmpExport,
      tmpSearch : String;
  begin
    result:=GetCSS(Params.Values['css']);

    if result='' then
    begin
      TBIHtmlHelper.TableClass:='';

      tmpButton:='';
      tmpButtonDisabled:='';
    end
    else
    begin
      TBIHtmlHelper.TableClass:='pure-table pure-table-striped';

      tmpButton:='pure-button';
      tmpButtonDisabled:='pure-button pure-button-disabled';
    end;

    if AURL='' then
       ANavigator:=TBIHtmlHelper.Navigator(ACursor,URLFromParams('start'),tmpButton,tmpButtonDisabled)
    else
       ANavigator:=TBIHtmlHelper.Navigator(ACursor,AURL,tmpButton,tmpButtonDisabled);

    tmpExport:=GetExportCode;
    tmpSearch:=GetSearchCode(Params.Values['search']);

    if (ANavigator<>'') or (tmpExport<>'') or (tmpSearch<>'') then
       result:=result+ANavigator+tmpExport+tmpSearch+TBIHtmlHelper.Return;
  end;

var tmp, tmpNav : String;
    tmpTotals : TDataItem;
    tmpFormat : String;
    tmpPlainTable : Boolean;
begin
  try
    {$IFDEF TEECHART}
    if not TBIWebCommonChart.ExportChart(AContext,ACursor,Params,AFormat) then
    {$ENDIF}
    begin
      tmpPlainTable:=SameText(AFormat,'table');

      if tmpPlainTable then
         tmpFormat:='.htm'
      else
         tmpFormat:=AFormat;

      if SameText(tmpFormat,'.htm') and (not tmpPlainTable) then
         tmp:=ExportHTMLHeader(tmpNav)
      else
      begin
         tmp:='';
         tmpNav:='';

         if tmpPlainTable then
            TBIHtmlHelper.TableClass:='';
      end;

      tmpTotals:=TotalsOf(Params,ACursor);
      try
        if tmpPlainTable then
           tmp:=tmp+CursorToText(ACursor,tmpFormat,nil,tmpTotals,True)
        else
           tmp:=tmp+CursorToText(ACursor,tmpFormat,GetText,tmpTotals);
        if tmpNav<>'' then
           tmp:=tmp+TBIHtmlHelper.Return+tmpNav;

        AContext.ContentText:=tmp;
      finally
        tmpTotals.Free;
      end;

      // Reset:
      TBIHtmlHelper.TableClass:='';
    end;
  finally
    ACursor.Filter:=nil;
  end;
end;

class function TDefaultModule.GetFilter(const AData:TDataItem; const AFilter:String):TExpression;
begin
  if AFilter='' then
     result:=nil
  else
     result:=TDataFilter.FromString(AData,AFilter);
end;

type
  TDataAccess=class(TDataItem);

procedure TDefaultModule.DataLink(const Sender:TBIExport; const AData:TDataItem; const AIndex:TInteger; var Text:String);
var tmp : String;
    tmpDest : TDataItem;
    tmpIndex : TNativeIntArray;
begin
  if Sender is TBIHtmlExport then
  begin
    // First column of a TDataInfo:
    if (AData.Parent is TDataInfo) and (AData=AData.Parent.Items[0]) then
       tmp:=TStore.OriginOf(TDataInfo(AData.Parent).Data,Data.Store)+'|'+Text
    else
    // First column of a TAllData:
    if (AData.Parent is TAllDataInfo) and (AData=AData.Parent.Items[0]) then
       tmp:=Text
    else
    if (not AData.AsTable) and (AData.Kind=TDataKind.dkUnknown) then
       if Data=nil then // <--- Assert Data<>nil !!
          tmp:=Text
       else
          tmp:=TStore.OriginOf(AData,Data.Store)+'|'+Text
    else
    if TDataAccess(AData).HasMaster then
    begin
      if TDataAccess(AData).IMaster.Index=nil then
         AData.CreateMasterIndex;

      tmpDest:=AData.Master;
      if (tmpDest.Parent<>nil) and tmpDest.Parent.AsTable then
         tmpDest:=tmpDest.Parent;

      tmpIndex:=TDataAccess(AData).IMaster.Index;

      if (AIndex<Length(tmpIndex)) and (Data<>nil) then // ?? internal error?
         tmp:=TStore.OriginOf(tmpDest,Data.Store)+'&start='+IntToStr(tmpIndex[AIndex])+'&max=1'
      else
         tmp:='';
    end
    else
       tmp:='';

    if tmp<>'' then
       Text:=TBIHtmlHelper.Link(Text,'?data='+TBIHtmlHelper.Escape(tmp)+'&format=.htm');
  end;
end;

function TDefaultModule.TotalsOf(const Params:TStrings; const ACursor:TDataCursor):TDataItem;
var tmpAgg : String;
    tmpAggregate : TAggregate;
begin
  result:=nil;

  tmpAgg:=Params.Values['totals'];

  if tmpAgg<>'' then
     if TAggregate.FromString(tmpAgg,tmpAggregate) then
        result:=CalcTotals(ACursor,tmpAggregate)
     else
        raise EBIException.CreateFmt(BIMsg_Summary_WrongAggregate,[tmpAgg]);
end;

class function TDefaultModule.CursorToText(var ACursor:TDataCursor;
                                           const AFormat:String;
                                           const GetText:TExportGetText=nil;
                                           const ATotals:TDataItem=nil;
                                           const APlainTable:Boolean=False):String;
var tmpClass : TBIExportClass;
    tmp : TBIExport;
begin
  result:='';

  tmpClass:=TBIExporters.GuessExtension(AFormat);

  if tmpClass<>nil then
  begin
    tmp:=tmpClass.Create;
    try
      if tmp.BinaryOnly then
         result:='' // cannot return as string
      else
      begin
        tmp.OnGetText:=GetText;
        tmp.Cursor:=ACursor;

        if tmp is TBIHTMLExport then
        begin
          TBIHTMLExport(tmp).Plain:=APlainTable;

          if APlainTable then
          begin
            TBIHTMLExport(tmp).Borders:=False;
            TBIHTMLExport(tmp).Colorizers:=nil;
            TBIHTMLExport(tmp).SortIcons:=False;
          end;
        end;

        tmp.Totals:=ATotals;  // grand totals

        // tmp.Layout:=ALayout; // record or table?
        result:=tmp.AsString;
      end;
    finally
      tmp.Free;
    end;
  end;
end;

type
  TDataItemAccess=class(TDataItem);

procedure TDefaultModule.AllData(const AContext: TWebContext);
begin
  ProcessSingleData(AContext.Params.Values['data'],'',AContext,'.htm',AContext.Params);
end;

class function TDefaultModule.CalcTotals(const ACursor:TDataCursor;
                                 const Aggregate:TAggregate):TDataItem;

  function CanAggregate(const AItem:TDataItem):Boolean;
  begin
    result:=AItem.Kind.IsNumeric and
           (not AItem.Primary) and
           (not TDataItemAccess(AItem).HasMaster);
  end;

var tmp : TSummary;
    tmpItems : TDataArray;
    tmpSum,
    tmpCalc,
    tmpOrigin,
    tmpItem : TDataItem;
    t,
    tmpPos : Integer;
begin
  result:=nil;

  tmp:=TSummary.Create(nil);
  try
    tmpItems:=ACursor.DataItems;

    if tmpItems=nil then
       tmpItems:=ACursor.Data.Items.AsArray;

    for t:=0 to High(tmpItems) do
    begin
      tmpItem:=tmpItems[t];

      if CanAggregate(tmpItem) then
         tmp.AddMeasure(tmpItem,Aggregate);
    end;

    if tmp.Valid then
    begin
      tmpSum:=tmp.Calculate;
      try
        result:=TDataItem.Create(True);

        tmpPos:=0;

        // Now insert empty items (the ones not measured)
        for t:=0 to High(tmpItems) do
        begin
          if CanAggregate(tmpItems[t]) then
          begin
            tmpOrigin:=tmpSum.Items[tmpPos];
            tmpCalc:=result.Items.Add(tmpItems[t].Name,tmpOrigin.Kind);
            tmpCalc.Resize(tmpOrigin.Count);
            tmpCalc.CopyFrom(0,tmpOrigin,0);
            Inc(tmpPos);
          end
          else
          begin
            tmpCalc:=result.Items.Add(tmpItems[t].Name,TDataKind.dkText);
            tmpCalc.Resize(1);

            if (tmpPos=0) and (t=0) then
               tmpCalc.TextData[0]:=Aggregate.ToString;
          end;
        end;

        result.Resize(1);

      finally
        tmpSum.Free;
      end;
    end;

  finally
    tmp.Free;
  end;
end;

{ TDataTree }

class function TDataTree.AsJSON(const AData: TDataItem): String;

  function CleanName(const AName:String):String;
  const Quote='"';
  begin
    result:={$IFDEF FPC}AnsiDequotedStr(Trim(AName),Quote){$ELSE}AName.Trim.DeQuotedString(Quote){$ENDIF};
  end;

  function Get(const Node:TDataItem):TJSONObject;
  var Items : TJSONArray;
      t : Integer;
  begin
    result:=TJSONObject.Create;
    try
      result.AddPair('name',CleanName(Node.Name));
      if TDataItemAccess(Node).HasMaster then
         result.AddPair('master',TJSONTrue.Create);

      if Node.Items.Count>0 then
      begin
        Items:=TJSONArray.Create;
        result.AddPair('items',Items);

        for t:=0 to Node.Items.Count-1 do
            Items.AddElement(Get(Node.Items[t]));
      end
      else
      if Node.Kind<>dkUnknown then
         result.AddPair('kind',Node.Kind.ToString);
    except
      result.Free;
      raise;
    end;
  end;

var Tree : TJSONObject;
begin
  Tree:=Get(AData);
  try
    result:=Tree.ToJSON;
  finally
    Tree.Free;
  end;
end;

end.
