unit DrillExplorerForm;

interface

uses System.Classes, Vcl.StdCtrls, DrillChartForm, BI.DataItem, BI.Analyzer, DrillSamples;

type
  TExplorer=class(TDrillForm)
    SourcesLabel: TLabel;
    Sources: TComboBox;
    TablesLabel: TLabel;
    Tables: TComboBox;
    DimsLabel: TLabel;
    Dims: TComboBox;
    MeasuresLabel: TLabel;
    Measures: TComboBox;
    procedure LoadSource(Sender:TObject);
    procedure AnalyzeTable(Sender:TObject);
    procedure Explore(Sender:TObject);
  protected
    Analyzer:TBIAnalyzer;
    Choices:TArray<TBIMeasureChoice>;
    Root:TDataItem;
    Samples:TDrillSamples;
    procedure ClearView;
    procedure Start; override;
    procedure UpdateTargets; override;
  public
    destructor Destroy; override;

  end;

var
  Explorer: TExplorer;

implementation

{$R *.dfm}

uses System.SysUtils, Winapi.Messages, Vcl.ExtCtrls, BI.Arrays,
     BI.Drill;

function Item(Box:TComboBox):TDataItem;
begin
  Result:=TDataItem(Box.Items.Objects[Box.ItemIndex]);
end;

procedure TExplorer.Start;
begin
  Samples:=TDrillSamples.Create;
  Analyzer:=TBIAnalyzer.Create;
  Measures.Perform(CB_SETDROPPEDWIDTH,520,0);
  Sources.Items.Assign(Samples.Names);
  Sources.ItemIndex:=Sources.Items.IndexOf('SQLite_Demo');
  if Sources.ItemIndex<0 then Sources.ItemIndex:=0;
  LoadSource(nil);
end;

destructor TExplorer.Destroy;
begin
  Analyzer.Free;
  inherited;
  Samples.Free;
end;

procedure TExplorer.ClearView;
begin
  Pending:=-1;
  FUpdatingGrid:=True;
  MainGrid.Data:=nil;
  DetailGrid.Data:=nil;
  Chart.Options.Items.Clear;
  Detail.Options.Items.Clear;
  Chart.Clear;
  Detail.Clear;
  Chart.Chart.Title.Caption:='';
  Detail.Chart.Title.Caption:='';
  FreeAndNil(PreviewData);
  FreeAndNil(Drill);
  Target.Clear;
  Target.Enabled:=False;
  Back.Enabled:=False;
  Home.Enabled:=False;
  Kind.Enabled:=False;
  Status.Caption:='No hi ha dimensions disponibles.';
end;

procedure TExplorer.LoadSource(Sender:TObject);
var Table,Preferred:TDataItem;
begin
  ClearView;
  Tables.Clear;
  Dims.Clear;
  Measures.Clear;
  Choices:=nil;
  Root:=Samples.Load(Sources.Text);
  for Table in Analyzer.Tables(Root,Preferred) do
    Tables.Items.AddObject(Table.Name,Table);
  if Tables.Items.Count=0 then Exit;
  Tables.ItemIndex:=Tables.Items.IndexOfObject(Preferred);
  AnalyzeTable(nil);
end;

procedure TExplorer.AnalyzeTable(Sender:TObject);
var Table,F:TDataItem;

  procedure AddDimension(Field:TDataItem);
  var S:string;
  begin
    if Dims.Items.IndexOfObject(Field)>=0 then Exit;
    S:=Field.Name;
    if Field.Parent<>Table then S:=Field.Parent.Name+'.'+S;
    Dims.Items.AddObject(S,Field);
  end;

begin
  ClearView;
  Table:=Item(Tables);
  Dims.Clear;
  Measures.Clear;
  for F in Analyzer.Dimensions(Table) do AddDimension(F);
  if Dims.Items.Count=0 then
    for F in Table.Items.AsArray do
      if Analyzer.Analyze(F).Role=frRelation then
        Dims.Items.AddObject(F.Name+' (clau)',F);
  if Dims.Items.Count=0 then Exit;
  Dims.ItemIndex:=Dims.Items.IndexOf('OrderDate');
  if Dims.ItemIndex<0 then Dims.ItemIndex:=0;
  Explore(nil);
end;

procedure TExplorer.Explore(Sender:TObject);
var D,Table,Best:TDataItem;
    Capacity,I,Matched:Integer;
    Choice:TBIMeasureChoice;
begin
  ClearView;
  if Dims.ItemIndex<0 then Exit;
  D:=Item(Dims);
  if Sender<>Measures then
  begin
    Table:=Item(Tables);
    Choices:=Analyzer.Measures(Table,D);
    Measures.Clear;
    for Choice in Choices do Measures.Items.AddObject(Choice.Caption,Choice.Field);
    Best:=Analyzer.BestMeasure(Table).Field;
    if Best<>nil then Measures.ItemIndex:=Measures.Items.IndexOfObject(Best);
    if Measures.ItemIndex<0 then Measures.ItemIndex:=Measures.Items.IndexOfObject(Table);
  end;
  if Measures.ItemIndex<0 then Exit;
  Drill:=Analyzer.CreateDrill(D,Choices[Measures.ItemIndex]);
  if Drill.Data.Count=0 then
  begin
    Status.Caption:='Sense resultats.';
    Exit;
  end;
  Route:=nil;
  Capacity:=0;
  for Table in TBIDrill.UniqueTables(Choices[Measures.ItemIndex].Fact) do
    Inc(Capacity,Table.Items.Count);
  SetLength(Selected,4*Capacity+1);
  SetLength(Path,Length(Selected));
  SetLength(Route,Length(Selected)+1);
  Route[0]:=D;
  Selected[0]:=0;
  ChartTitle:=Measures.Text;
  Kind.Enabled:=True;
  Display;
  Choice:=Choices[Measures.ItemIndex];
  if (Choice.Field=Choice.Fact) and (D.Parent<>Choice.Fact) then
  begin
    Matched:=0;
    for I:=0 to Drill.Data.Count-1 do
      Inc(Matched,Round(Drill.Data.Items[1].NumberAt(I)));
    if Matched<Choice.Fact.Count then
      Status.Caption:=Format('%d de %d files sense valor per a aquesta dimensió.',
                             [Choice.Fact.Count-Matched,Choice.Fact.Count]);
  end;
end;

procedure TExplorer.UpdateTargets;
const Periods:array[0..2] of string=('Trimestre','Mes','Dia');
var F:TDataItem;
    I,L:Integer;
begin
  L:=Drill.Level;
  Target.Clear;
  for F in Drill.Candidates(Route[L],Selected[L]) do
  begin
    I:=Dims.Items.IndexOfObject(F);
    if I<0 then
    begin
      if Analyzer.Analyze(F).Role in [frDimension,frTime] then
        Target.Items.AddObject(F.Parent.Name+'.'+F.Name,F);
      Continue;
    end;
    if (F=Route[L]) and (F.Kind=dkDateTime) and (L<=High(Periods)) then
      Target.Items.AddObject(Periods[L],F)
    else Target.Items.AddObject(Dims.Items[I],F);
  end;
  Target.Enabled:=Target.Items.Count>1;
  Target.ItemIndex:=Target.Items.IndexOfObject(Route[L+1]);
  Route[L+1]:=nil;
  if Target.Items.Count=0 then Exit;
  if Target.ItemIndex<0 then Target.ItemIndex:=0;
  Route[L+1]:=Item(Target);
end;

end.


