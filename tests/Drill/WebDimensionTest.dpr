program WebDimensionTest;
{$APPTYPE CONSOLE}

uses System.SysUtils, System.Classes, System.RegularExpressions, Vcl.Forms,
     BI.DataItem, BI.Persist, BI.Query, BI.Web.Context, BI.Web.Dimensions,
     BI.Web.Common.Chart;

procedure Check(OK:Boolean; const MessageText:String);
begin
  if not OK then raise Exception.Create(MessageText);
end;

procedure Run(const Root:TDataItem; const Field,Path,SQL:string; Calendar:Boolean);
var Q:TBIQuery;
    Params:TStringList;
    Context:TWebContext;
    Cursor:TDimensionCursor;
    Value:Double;
    Step,Choice,Previous:String;
    Level:Integer;

  function Render(const Pick:string):Boolean;
  begin
    Cursor.Free;
    Cursor:=TDimensionCursor.Create(nil);
    Params.Values['dimpath']:=Step;
    Params.Values['dimpick']:=Pick;
    Context.ContentText:='';
    Context.ContentType:='';
    result:=Cursor.PrepareDrill(Q,Params,Context);
    if result then
    begin
      Cursor.GuessItems('');
      Check(TBIWebCommonChart.ExportChart(Context,Cursor,Params,'.auto'),'Chart export');
    end;
  end;

  function Total:Double;
  var I:Integer;
  begin
    result:=0;
    for I:=0 to Cursor.Data.Count-1 do
      if not Cursor.Data.Items[1].Missing[I] then
        result:=result+Cursor.Data.Items[1].NumberAt(I);
  end;

  function FirstPath:String;
  var M:TMatch;
  begin
    M:=TRegEx.Match(Context.ContentText,'dimpath=([0-9.,]+)" style="cursor:pointer"');
    Check(M.Success,'No automatic child');
    result:=M.Groups[1].Value;
  end;

begin
  Q:=TBIQuery.Create(nil);
  Params:=TStringList.Create;
  Context:=TWebContext.Create;
  Cursor:=nil;
  try
    Params.Values['folder']:='_sample_AdventureWorksDW';
    Params.Values['node']:='11';
    Params.Values['rows']:='[{"field":"'+Field+'","path":'+Path+'}]';
    Params.Values['measures']:='[{"field":"SalesAmount","path":["FactInternetSales","SalesAmount"],"operation":"sum"}]';
    if Calendar then Params.Values['rows']:=StringReplace(Params.Values['rows'],'}]',',"dateFormat":"Year"}]',[]);
    if SQL.Contains('where') then
      Params.Values['filters']:='[{"field":"SalesAmount","path":["FactInternetSales","SalesAmount"],"comparator":"greater","operand":"500"}]';
    Q.Parse(Root.Items[11],SQL);
    Q.RemoveMissing.Rows:=Params.Values['filters']<>'';
    Q.Dimensions[0].Style:=TDimensionStyle.Row;
    Check(TDimensionCursor.Supports(Q,Params),'Query not supported');
    Step:='';
    Value:=0;
    for Level:=0 to 3 do
    begin
      Check(Render(''),'Replay failed');
      Writeln(Cursor.Data.Items[0].Name,' ',Cursor.Data.Count,' ',Total:0:4,' ',Context.ContentType);
      Check(Context.ContentText.Contains('id="drill-up"')=(Level>0),'Wrong Up button state');
      if Level>0 then
      begin
        Check(Cursor.UpURL.EndsWith(Previous),'Wrong parent');
        if not Calendar then Check(Cursor.Data.Items[0].Name=Choice,'Wrong hierarchy');
      end;
      Previous:=Step;
      if Level>0 then Check(Abs(Total-Value)<0.001,'Child sum does not match parent');
      if Calendar and (Level=3) then
      begin
        Check(not Context.ContentText.Contains('dimpath='+Step+','),'Day should end drill');
        Break;
      end;
      if not Calendar and (Level=2) then Break;
      Check(Cursor.Data.Count>0,'No detail');
      Value:=Cursor.Data.Items[1].NumberAt(0);
      if Calendar then
      begin
        if Step<>'' then Step:=Step+',';
        Step:=Step+'0.0.0';
        Check(Context.ContentText.Contains('dimpath='+Step+'"'),'No date link');
      end
      else
      begin
        if SQL.Contains('where') then Check(Context.ContentText.Contains('&amp;filters='),'Lost filter');
        Check(not Context.ContentText.Contains('dimpick='),'Unexpected menu');
        if Level=0 then Choice:='EnglishProductSubcategoryName' else Choice:='EnglishProductName';
        Step:=FirstPath;
      end;
    end;
    Step:='0.99999.0';
    Check(not Render(''),'Out of range row accepted');
    Step:='0.0.-1';
    Check(not Render(''),'Invalid dimension accepted');
  finally
    Cursor.Free;
    Context.ResponseStream.Free;
    Context.Free;
    Params.Free;
    Q.Free;
  end;
end;

const Base='sampledata\AdventureWorksDW';
var Root:TDataItem;
begin
  try
    Application.Initialize;
    Root:=TPersistence.Load(Base+'.bi');
    try
      TDataPersistence.Load(Base+'.databi',Root,True);
      Run(Root,'OrderDate','["FactInternetSales","OrderDate"]',
          'sum(SalesAmount) group by Year(OrderDate)',True);
      Run(Root,'EnglishProductCategoryName','["FactInternetSales","DimProductCategory","EnglishProductCategoryName"]',
          'sum(SalesAmount) group by DimProductCategory.EnglishProductCategoryName',False);
      Run(Root,'EnglishProductCategoryName','["FactInternetSales","DimProductCategory","EnglishProductCategoryName"]',
          'sum(SalesAmount) group by DimProductCategory.EnglishProductCategoryName where SalesAmount>500',False);
    finally
      Root.Free;
    end;
    Writeln('OK  WebDimension');
  except
    on E:Exception do
    begin
      Writeln(E.Message);
      ExitCode:=1;
    end;
  end;
end.
