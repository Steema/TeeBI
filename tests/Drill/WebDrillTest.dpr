program WebDrillTest;
{$APPTYPE CONSOLE}

uses System.SysUtils, System.Classes, Vcl.Forms, BI.DataItem, BI.DataSource,
     BI.Persist, BI.Web.Context, BI.Web.Common.Chart, BI.Web.Drill;

procedure Check(const Condition:Boolean; const MessageText:String);
begin
  if not Condition then raise Exception.Create(MessageText);
end;

procedure Run;
const Base='sampledata\AdventureWorksDW';
var Root:TDataItem;
    Params:TStringList;
    Context:TWebContext;

  procedure Chart(const ExplicitFields:Boolean);
  var Cursor:TDataCursor;
  begin
    Cursor:=TDataCursor.Create(nil);
    try
      Cursor.Data:=Root.Items[0];
      Cursor.GuessItems('');
      if ExplicitFields then
      begin
        Params.Values['charty']:='ProductCategoryKey';
        Params.Values['charttext']:='EnglishProductCategoryName';
        Params.Values['series']:='Bar';
      end;
      Check(TBIWebCommonChart.ExportChart(Context,Cursor,Params,'.auto'),'Export failed');
      Check(Context.ContentType='image/svg+xml','Expected SVG');
      Check(Context.ContentText.Contains('node=0&amp;drill=0:0"'),'Missing first drill link');
      if ExplicitFields then
         Check(Context.ContentText.Contains('Bikes: 1</title>'),'Explicit data changed')
      else
         Check(Context.ContentText.Contains('Bikes: 3</title>'),'Wrong detail count');
    finally
      Cursor.Free;
    end;
  end;

  function Detail(const Node,Row:Integer; const Target:String=''):String;
  begin
    Params.Values['node']:=IntToStr(Node);
    Params.Values['drill']:=IntToStr(Node)+':'+IntToStr(Row);
    Params.Values['detail']:=Target;
    Check(TWebDrill.Respond(Root.Items[Node],Params,Context),'Missing response');
    result:=Context.ContentText;
  end;

var HTML:String;
begin
  Root:=TPersistence.Load(Base+'.bi');
  Params:=TStringList.Create;
  Context:=TWebContext.Create;
  try
    TDataPersistence.Load(Base+'.databi',Root,True);
    Params.Values['folder']:='_sample_AdventureWorksDW';
    Params.Values['node']:='0';
    Chart(False);
    Chart(True);
    HTML:=Detail(0,0);
    Check(HTML.Contains('DimProductSubcategory (3)') and HTML.Contains('Mountain Bikes') and
          HTML.Contains('Touring Bikes') and HTML.Contains('Road Bikes'),'Wrong filtered rows');
    Check(Detail(0,1).Contains('DimProductSubcategory (14)'),'Second row');
    Check(Detail(1,0).Contains('DimProduct (38)'),'Product detail');
    HTML:=Detail(2,0);
    Check(HTML.Contains('FactInternetSales') and HTML.Contains('FactResellerSales'),'Multiple choices');
    Check(Detail(2,0,'11').Contains('FactInternetSales ('),'Chosen detail');
    Check(not Detail(0,0,'11').Contains('<table>'),'Unrelated target');
    Check(not Detail(0,-1).Contains('<table>'),'Negative index');
    Check(not Detail(0,4).Contains('<table>'),'Index beyond end');
    Check(not Detail(11,0).Contains('<table>'),'No detail');
    Params.Values['node']:='1';
    Check(not TWebDrill.Respond(Root.Items[1],Params,Context),'Stale node');
  finally
    Context.ResponseStream.Free;
    Context.Free;
    Params.Free;
    Root.Free;
  end;
end;

begin
  try
    Application.Initialize;
    Run;
    Writeln('OK  WebDrill');
  except
    on E:Exception do
    begin
      Writeln(E.Message);
      ExitCode:=1;
    end;
  end;
end.
