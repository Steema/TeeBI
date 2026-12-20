unit DrillChartForm;

interface

uses System.Classes, System.SysUtils, Winapi.Windows, Winapi.Messages,
  Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Graphics, Vcl.ComCtrls,
  VCLBI.Grid, BI.Dataset, BI.DataSource,
  VCLTee.TeEngine, VCLTee.Series, VCLBI.Chart, VCLBI.Chart.Plugin,
  BI.Arrays, BI.DataItem, BI.Query, BI.Summary, BI.Drill;

type
  TDrillForm=class(TForm)
  protected
    Chart,Detail:TBIChart;
    MainGrid,DetailGrid:TBIGrid;
    MainPages,DetailPages:TPageControl;
    Target:TComboBox;
    Example:TComboBox;
    Dates:TDataItem;
    GeoData,Counties,Towns:TDataItem;
    Route:array of TDataItem;
    LeftPanel:TPanel;
    PreviewData:TDataItem;
    Selected:array of Integer;
    Month:TDataItem;
    Kind:TComboBox;
    Back,Home:TButton;
    Status:TLabel;
    Sales:TDataItem;
    Fields:array[0..2] of TDataItem;
    Path:array of string;
    Drill:TBIDrill;
    Pending:Integer;
    ChartTitle,Units:string;
    procedure SwitchData(Sender:TObject);
    function DimensionName(Field:TDataItem):string;
    procedure Start; virtual;
    procedure BuildData;

    procedure Display;
    procedure UpdateTargets; virtual;
    procedure GridChanged(Sender:TObject);
    procedure GridDown(Sender:TObject);
    procedure ShowDetail(Row:Integer);
    procedure FitPanels(Sender:TObject);
    procedure DetailPressed(Sender:TObject; Button:TMouseButton; Shift:TShiftState; X,Y:Integer);
    procedure Change(Sender:TObject);
    procedure MousePressed(Sender:TObject; Button:TMouseButton; Shift:TShiftState; X,Y:Integer);
    procedure Navigate(var Msg:TMessage); message WM_APP+42;
    procedure KeyPressed(Sender:TObject; var Key:Word; Shift:TShiftState);
  public
    constructor Create(AOwner:TComponent); override;
    destructor Destroy; override;
    procedure Verify;
  end;

implementation

uses DrillGeo, BI.Expression;

const PeriodNames:array[0..3] of string=('Any','Trimestre','Mes','Dia');

procedure SelectRow(Grid:TBIGrid; Row:Integer);
var I:Integer;
    Cursor:TDataCursor;
begin
  Cursor:=TBIDataset(Grid.DataSource.DataSet).Cursor;
  if Cursor.Index=nil then
     Grid.CurrentRow:=Row
  else
     for I:=0 to High(Cursor.Index) do
         if Cursor.Index[I]=Row then
         begin
           Grid.CurrentRow:=I;
           Exit;
         end;
end;

constructor TDrillForm.Create(AOwner:TComponent);
var Bar:TPanel;

  function NewButton(const Text:string; X:Integer):TButton;
  begin
    result:=TButton.Create(Self);
    result.Parent:=Bar;
    result.SetBounds(X,14,92,32);
    result.Caption:=Text;
    result.OnClick:=Change;
  end;

  function NewPanel(Alignment:TAlign):TPanel;
  begin
    result:=TPanel.Create(Self);
    result.Parent:=Self;
    result.Align:=Alignment;
    result.BevelOuter:=bvNone;
    result.Padding.SetBounds(6,0,6,0);
  end;

  procedure NewViews(Panel:TPanel; out Pages:TPageControl; out Plot:TBIChart; out Grid:TBIGrid);

    function Tab(const Text:string):TTabSheet;
    begin
      result:=TTabSheet.Create(Pages);
      result.PageControl:=Pages;
      result.Caption:=Text;
    end;

  begin
    Pages:=TPageControl.Create(Panel);
    Pages.Parent:=Panel;
    Pages.Align:=alClient;
    Plot:=TBIChart.Create(Panel);
    Plot.Parent:=Tab('Gràfic');
    Plot.Align:=alClient;
    Plot.TrackRows:=True;
    Plot.Options.Others:=TBIChartOthers.No;
    Plot.Options.Direction:=TBIChartDirection.Rows;
    Grid:=TBIGrid.Create(Panel);
    Grid.Parent:=Tab('Taula');
    Grid.Align:=alClient;
    Grid.ReadOnly:=True;
    Pages.ActivePageIndex:=0;
  end;

begin
  inherited CreateNew(AOwner);
  Caption:='TeeBI  |  Drill interactiu';
  Position:=poScreenCenter;
  ClientWidth:=1160;
  ClientHeight:=580;
  Constraints.MinWidth:=920;
  Constraints.MinHeight:=400;
  Font.Name:='Segoe UI';
  Font.Size:=10;
  KeyPreview:=True;
  OnKeyDown:=KeyPressed;
  Bar:=TPanel.Create(Self);
  Bar.Parent:=Self;
  Bar.Align:=alTop;
  Bar.Height:=60;
  Bar.BevelOuter:=bvNone;
  Home:=NewButton('Inici',16);
  Back:=NewButton('Enrere',116);
  Kind:=TComboBox.Create(Self);
  Kind.Parent:=Bar;
  Kind.Style:=csDropDownList;
  Kind.SetBounds(230,16,210,30);
  Kind.Items.Add('Barres verticals');
  Kind.Items.Add('Barres horitzontals');
  Kind.Items.Add('Sectors');
  Kind.ItemIndex:=0;
  Kind.OnChange:=Change;
  Target:=TComboBox.Create(Self);
  Target.Parent:=Bar;
  Target.Style:=csDropDownList;
  Target.SetBounds(536,16,190,30);
  Target.OnChange:=Change;
  Example:=TComboBox.Create(Self);
  Example.Parent:=Bar;
  Example.Style:=csDropDownList;
  Example.SetBounds(744,16,150,30);
  Example.Items.Add('Territoris');
  Example.Items.Add('Geo · Catalunya');
  Example.Items.Add('Calendari');
  Example.ItemIndex:=0;
  Example.OnChange:=SwitchData;
  with TLabel.Create(Self) do
  begin
    Parent:=Bar;
    SetBounds(470,20,60,24);
    Caption:='Detall';
  end;
  Status:=TLabel.Create(Self);
  Status.Parent:=Self;
  Status.AutoSize:=False;
  Status.Height:=48;
  Status.Align:=alBottom;
  Status.Layout:=tlCenter;
  Status.Alignment:=taCenter;
  LeftPanel:=NewPanel(alLeft);
  NewViews(LeftPanel,MainPages,Chart,MainGrid);
  NewViews(NewPanel(alClient),DetailPages,Detail,DetailGrid);
  MainGrid.OnDblClick:=GridDown;
  OnResize:=FitPanels;
  FitPanels(nil);
  Chart.Chart.OnMouseDown:=MousePressed;
  Detail.Chart.OnMouseDown:=DetailPressed;
  Start;
end;

procedure TDrillForm.Start;
begin
  ChartTitle:='Vendes de mostra (€)';
  Units:=' €';
  BuildData;
  SwitchData(nil);
end;

destructor TDrillForm.Destroy;
begin
  OnResize:=nil;
  if MainGrid<>nil then MainGrid.OnDataChange:=nil;
  MainGrid.Free;
  DetailGrid.Free;
  Detail.Free;
  PreviewData.Free;
  Chart.Free;
  Drill.Free;
  GeoData.Free;
  Dates.Free;
  Sales.Free;
  inherited;
end;

procedure TDrillForm.FitPanels(Sender:TObject);
begin
  LeftPanel.Width:=ClientWidth div 2;
end;

procedure TDrillForm.BuildData;
const Regions:array[0..3] of string=('Catalunya','Aragó','País Valencià','Illes Balears');
      Cities:array[0..7] of string=('Girona','Barcelona','Saragossa','Osca',
        'València','Alacant','Palma','Maó');
      Products:array[0..2] of string=('Cafè','Te','Cacau');
      Months:array[0..2] of string=('Gener','Febrer','Març');
var I:Integer;
    Amount:TDataItem;
begin
  Sales:=TDataItem.Create(True);
  Fields[0]:=Sales.Items.Add('Territori',dkText);
  Fields[1]:=Sales.Items.Add('Ciutat',dkText);
  Fields[2]:=Sales.Items.Add('Producte',dkText);
  Month:=Sales.Items.Add('Mes',dkText);
  Amount:=Sales.Items.Add('Vendes',dkInt32);
  Sales.Resize(72);
  for I:=0 to 71 do
  begin
    Fields[0].TextData[I]:=Regions[I div 18];
    Fields[1].TextData[I]:=Cities[I div 9];
    Fields[2].TextData[I]:=Products[(I div 3) mod 3];
    Month.TextData[I]:=Months[I mod 3];
    Amount.Int32Data[I]:=150+((I*173+49) mod 730);
  end;
end;

function TDrillForm.DimensionName(Field:TDataItem):string;
begin
  if Example.ItemIndex=2 then Exit(PeriodNames[Drill.Level]);
  if (Field.Parent=Towns) or (Field.Parent=Counties) then
     result:=Field.Parent.Name
  else
     result:=Field.Name;
end;

procedure TDrillForm.SwitchData(Sender:TObject);
var Q:TBIQuery;
    NewDrill:TBIDrill;
    Source,First,Second,Amount:TDataItem;
    I:Integer;
begin
  if Example.ItemIndex=2 then
  begin
    if Dates=nil then
    begin
      Dates:=TDataItem.Create(True);
      First:=Dates.Items.Add('Data',dkDateTime);
      Amount:=Dates.Items.Add('Vendes',dkInt32);
      Dates.Resize(Trunc(EncodeDate(2027,1,1)-EncodeDate(2024,1,1)));
      for I:=0 to Dates.Count-1 do
      begin
        First.DateTimeData[I]:=EncodeDate(2024,1,1)+I;
        Amount.Int32Data[I]:=100+((I*173+49) mod 730);
      end;
    end;
    Source:=Dates;
    First:=Dates['Data'];
    Second:=First;
  end
  else if Example.ItemIndex=1 then
  begin
    if GeoData=nil then GeoData:=GeoSales(Counties,Towns);
    Source:=GeoData;
    First:=Counties['Name'];
    Second:=Towns['Name'];
  end
  else
  begin
    Source:=Sales;
    First:=Fields[0];
    Second:=Fields[1];
  end;
  Q:=TBIQuery.Create(nil);
  try
    Q.Dimensions.Add(First);
    if Source=Dates then Q.Dimensions[0].DatePart:=TDateTimePart.Year;
    Q.Measures.Add(Source['Vendes'],TAggregate.Sum);
    Q.RemoveMissing.Rows:=True;
    NewDrill:=TBIDrill.Create(Q);
  finally
    Q.Free;
  end;
  MainGrid.OnDataChange:=nil;
  MainGrid.Data:=nil;
  Chart.Options.Items.Clear;
  Drill.Free;
  Drill:=NewDrill;
  SetLength(Route,4);
  SetLength(Selected,3);
  SetLength(Path,3);
  Route[0]:=First;
  Route[1]:=Second;
  Selected[0]:=0;
  Display;
end;

procedure TDrillForm.UpdateTargets;
var L,I:Integer;
    Field:TDataItem;
begin
  L:=Drill.Level;
  Target.Clear;
  for Field in Drill.Candidates(Route[L],Selected[L]) do
      if Example.ItemIndex=2 then Target.Items.AddObject(PeriodNames[L+1],Field)
      else Target.Items.AddObject(DimensionName(Field),Field);
  Target.Enabled:=Target.Items.Count>1;
  if Target.Items.Count=0 then
  begin
    Route[L+1]:=nil;
    Exit;
  end;
  I:=Target.Items.IndexOfObject(Route[L+1]);
  if I<0 then I:=0;
  Target.ItemIndex:=I;
  Route[L+1]:=TDataItem(Target.Items.Objects[I]);
end;

procedure TDrillForm.Display;
var I:Integer;
    Title:string;
begin
  Pending:=-1;
  UpdateTargets;
  MainGrid.OnDataChange:=nil;
  MainGrid.Data:=Drill.Data;
  MainGrid.OnDataChange:=GridChanged;
  Back.Enabled:=Drill.CanUp;
  Home.Enabled:=Drill.CanUp;
  case Kind.ItemIndex of
    0: Chart.Options.Series2D:=TBarSeries;
    1: Chart.Options.Series2D:=THorizBarSeries;
    2: Chart.Options.Series2D:=TPieSeries;
  end;
  Chart.Fill(Drill.Data.Items.AsArray);
  Chart.Chart.View3D:=False;
  Chart.Chart.Zoom.Allow:=False;
  Title:=ChartTitle;
  for I:=0 to Drill.Level-1 do
      Title:=Title+'   /   '+Path[I];
  Chart.Chart.Title.Caption:=Title+'   /   '+DimensionName(Route[Drill.Level]);
  Chart.Chart.Title.Visible:=True;
  Detail.Options.Series2D:=Chart.Options.Series2D;
  ShowDetail(Selected[Drill.Level]);
  if Target.Items.Count=0 then
     Status.Caption:='No hi ha més dimensions disponibles.'
  else if Drill.Level=High(Selected) then
     Status.Caption:='Selecciona una fila o un punt per veure el detall per '+Target.Text+'. Retrocés per pujar.'
  else
     Status.Caption:='Clic per veure el detall a la dreta. Doble clic per baixar a '+Target.Text+'.';
end;

procedure TDrillForm.ShowDetail(Row:Integer);
var Next,View:TDataItem;
    I,L:Integer;
    R:TInteger;
    S:TChartSeries;
begin
  L:=Drill.Level;
  Next:=Route[L+1];
  Selected[L]:=Row;
  if Next=nil then
  begin
    DetailGrid.Data:=nil;
    Detail.Options.Items.Clear;
    Detail.Clear;
    Detail.Chart.Title.Caption:='';
    FreeAndNil(PreviewData);
    Exit;
  end;
  View:=Drill.Preview(Route[L],Row,Next);
  if View=nil then Exit;
  Detail.Options.Items.Clear;
  DetailGrid.Data:=nil;
  PreviewData.Free;
  PreviewData:=View;
  Selected[L]:=Row;
  MainGrid.OnDataChange:=nil;
  try
    SelectRow(MainGrid,Row);
  finally
    MainGrid.OnDataChange:=GridChanged;
  end;
  DetailGrid.Data:=View;
  Detail.Fill(View.Items.AsArray);
  Detail.Chart.View3D:=False;
  Detail.Chart.Zoom.Allow:=False;
  Detail.Chart.Title.Caption:=Drill.Data.Items[0].DataToString(Row)+'   /   '+Target.Text+Units;
  Detail.Chart.Title.Visible:=True;
  if Chart.Chart.SeriesCount=0 then Exit;
  S:=Chart.Chart[0];
  for I:=0 to S.Count-1 do
      if Chart.PointToRow(S,I,R) then
         if R=Row then S.ValueColor[I]:=$00A16114
         else S.ValueColor[I]:=$00E4CDB1;
end;

procedure TDrillForm.GridChanged(Sender:TObject);
var Row:Integer;
begin
  Row:=MainGrid.CurrentRow;
  if (Row<0) or not MainGrid.DataSource.DataSet.Active then Exit;
  Row:=TBIDataset(MainGrid.DataSource.DataSet).Cursor.Position(Row);
  if (Row>=0) and (Row<Drill.Data.Count) and (Row<>Selected[Drill.Level]) then
  begin
    ShowDetail(Row);
    Status.Caption:=Drill.Data.Items[0].DataToString(Row)+'   /   '+Target.Text;
  end;
end;

procedure TDrillForm.GridDown(Sender:TObject);
begin
  if (Target.Items.Count>0) and (Drill.Level<High(Selected)) and (Pending<0) then
  begin
    Pending:=Selected[Drill.Level];
    PostMessage(Handle,WM_APP+42,0,0);
  end;
end;

procedure TDrillForm.DetailPressed(Sender:TObject; Button:TMouseButton; Shift:TShiftState; X,Y:Integer);
var S:TChartSeries;
    Point:Integer;
    Row:TInteger;
begin
  if Button<>mbLeft then Exit;
  S:=Detail.Chart.SeriesList.Clicked(X,Y,Point);
  if Detail.PointToRow(S,Point,Row) then
  begin
     SelectRow(DetailGrid,Row);
     Status.Caption:=Format('%s    ·    %s'+Units+'    |    Detall    ·    Fila %d',
       [PreviewData.Items[0].DataToString(Row),PreviewData.Items[1].DataToString(Row),Row]);
  end;
end;

procedure TDrillForm.Change(Sender:TObject);
begin
  if Sender=Target then
  begin
    Route[Drill.Level+1]:=TDataItem(Target.Items.Objects[Target.ItemIndex]);
    ShowDetail(Selected[Drill.Level]);
    Status.Caption:='Doble clic per baixar a '+Target.Text+'.';
    Exit;
  end;
  if (Sender=Back) or (Sender=Home) then
  begin
    Chart.Options.Items.Clear;
    MainGrid.OnDataChange:=nil;
    MainGrid.Data:=nil;
    if Sender=Back then Drill.Up else Drill.Reset;
  end;
  Display;
end;

procedure TDrillForm.KeyPressed(Sender:TObject; var Key:Word; Shift:TShiftState);
begin
  if (Key=VK_BACK) and (Drill<>nil) and Drill.CanUp then
  begin
    Key:=0;
    Change(Back);
  end;
end;

procedure TDrillForm.MousePressed(Sender:TObject; Button:TMouseButton; Shift:TShiftState; X,Y:Integer);
var S:TChartSeries;
    Point:Integer;
    Row:TInteger;
begin
  if Button<>mbLeft then Exit;
  S:=Chart.Chart.SeriesList.Clicked(X,Y,Point);
  if not Chart.PointToRow(S,Point,Row) then Exit;
  if Selected[Drill.Level]<>Row then ShowDetail(Row);
  Status.Caption:=Format('%s    ·    %s'+Units+'    |    Punt %d    ·    Fila %d',
    [Drill.Data.Items[0].DataToString(Row),Drill.Data.Items[1].DataToString(Row),Point,Row]);
  if ssDouble in Shift then GridDown(Sender);
end;

procedure TDrillForm.Navigate(var Msg:TMessage);
var L,Row:Integer;
begin
  Row:=Pending;
  Pending:=-1;
  if Drill=nil then Exit;
  L:=Drill.Level;
  if (Row<0) or (L>=High(Selected)) then Exit;
  Path[L]:=Drill.Data.Items[0].DataToString(Row);
  if Drill.Down(Route[L],Row,Route[L+1]) then
  begin
    Route[L+2]:=nil;
    Selected[L+1]:=0;
    Display;
  end;
end;

procedure TDrillForm.Verify;

  procedure ClickPoint(const Descend:Boolean);
  var X,Y,Index,L:Integer;
      J:Integer;
      Total:Double;
      Row:TInteger;
      S:TChartSeries;
      Pos:LPARAM;
      LabelText:string;
  begin
    Chart.Chart.TeeCreateBitmap.Free;
    L:=Drill.Level;
    for Y:=1 to Chart.Chart.Height div 10 do
      for X:=1 to Chart.Chart.Width div 10 do
      begin
        S:=Chart.Chart.SeriesList.Clicked(X*10,Y*10,Index);
        if not Chart.PointToRow(S,Index,Row) then Continue;
        if Row=Selected[L] then Continue;
        LabelText:=Drill.Data.Items[0].DataToString(Row);
        Pos:=MakeLParam(X*10,Y*10);
        Chart.Chart.Perform(WM_LBUTTONDOWN,MK_LBUTTON,Pos);
        Chart.Chart.Perform(WM_LBUTTONUP,0,Pos);
        if System.Pos(LabelText,Status.Caption)<>1 then raise Exception.Create('click');
        if (Drill.Level<>L) or (Selected[L]<>Row) or
           (System.Pos(LabelText,Detail.Chart.Title.Caption)<>1) then
           raise Exception.Create('preview selection');
        Total:=0;
        for J:=0 to Detail.Chart[0].Count-1 do
            Total:=Total+Detail.Chart[0].MandatoryValueList[J];
        if Total<>Drill.Data.Items[1].NumberAt(Row) then
           raise Exception.Create('preview total');
        if not Descend then Exit;
        Chart.Chart.Perform(WM_LBUTTONDBLCLK,MK_LBUTTON,Pos);
        Chart.Chart.Perform(WM_LBUTTONUP,0,Pos);
        Application.ProcessMessages;
        if (Drill.Level<>L+1) or (Path[L]<>LabelText) then
           raise Exception.CreateFmt('double click, chart %d',[Kind.ItemIndex]);
        Exit;
      end;
    raise Exception.Create('no point');
  end;

var I:Integer;
begin
  Position:=poDesigned;
  Left:=-30000;
  Show;
  for I:=0 to 2 do
  begin
    Kind.ItemIndex:=I;
    Change(Kind);
    if Chart.Chart[0].Count<>4 then raise Exception.Create('root');
    ClickPoint(True);
    if Chart.Chart[0].Count<>2 then raise Exception.Create('cities');
    ClickPoint(True);
    if Chart.Chart[0].Count<>3 then raise Exception.Create('products');
    ClickPoint(False);
    if Detail.Chart[0].Count<>3 then raise Exception.Create('months');
    Change(Back);
    if (Drill.Level<>1) or (System.Pos(Path[1],Detail.Chart.Title.Caption)<>1) then
       raise Exception.Create('back');
    Change(Home);
    if (Drill.Level<>0) or (System.Pos(Path[0],Detail.Chart.Title.Caption)<>1) then
       raise Exception.Create('home');
  end;
  MainPages.ActivePageIndex:=1;
  DetailPages.ActivePageIndex:=1;
  Target.ItemIndex:=Target.Items.IndexOfObject(Fields[2]);
  Change(Target);
  if (Target.Items.Count<>3) or (DetailGrid.Data.Count<>3) then
     raise Exception.Create('product preview');
  MainGrid.CurrentRow:=1;
  if Selected[0]<>1 then raise Exception.Create('grid selection');
  TBIDataset(MainGrid.DataSource.DataSet).Cursor.Index:=[3,2,1,0];
  MainGrid.CurrentRow:=0;
  if (Selected[0]<>3) or (MainGrid.CurrentRow<>0) then
     raise Exception.Create('sorted selection');
  MainGrid.OnDblClick(MainGrid);
  Application.ProcessMessages;
  if (Drill.Level<>1) or (Drill.Query.Dimensions[0].Data<>Fields[2]) or
     (Target.Items.Count<>2) then raise Exception.Create('grid drill');
  DetailPages.ActivePageIndex:=0;
  Change(Back);
  if (Target.Text<>Fields[2].Name) or (Selected[0]<>3) or
     (MainPages.ActivePageIndex<>1) or (DetailPages.ActivePageIndex<>0) then
     raise Exception.Create('restore detail and tabs');
  Example.ItemIndex:=1;
  SwitchData(nil);
  if (MainGrid.Data.Count<>Counties.Count) or (Target.Text<>'Municipis') then
     raise Exception.Create('geo dimensions');
  MainGrid.CurrentRow:=1;
  GridDown(MainGrid);
  Application.ProcessMessages;
  if (Drill.Level<>1) or (Route[1]<>Towns['Name']) or (Target.Items.Count<>2) then
     raise Exception.Create('geo drill');
  Example.ItemIndex:=2;
  SwitchData(nil);
  if DetailGrid.Data.Count<>4 then raise Exception.Create('quarters');
  GridDown(MainGrid);
  Application.ProcessMessages;
  if DetailGrid.Data.Count<>3 then raise Exception.Create('months');
  MainGrid.CurrentRow:=0;
  GridDown(MainGrid);
  Application.ProcessMessages;
  MainGrid.CurrentRow:=1;
  if DetailGrid.Data.Count<>29 then raise Exception.Create('February 2024');
  Example.ItemIndex:=0;
  SwitchData(nil);
  if MainGrid.Data.Count<>4 then raise Exception.Create('return to sample');
end;

end.

