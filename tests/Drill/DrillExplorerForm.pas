unit DrillExplorerForm;

interface

uses System.Classes, Vcl.StdCtrls, DrillChartForm, BI.DataItem, BI.Analyzer;

type
  TExplorer=class(TDrillForm)
  protected
    Sources,Tables,Dims,Measures:TComboBox;
    Analyzer:TBIAnalyzer;
    Choices:TArray<TBIMeasureChoice>;
    Root:TDataItem;
    Containers:TStringList;
    Folder:string;
    function LoadContainer(const Name:string):TDataItem;
    procedure ClearView;
    procedure LoadSource(Sender:TObject);
    procedure AnalyzeTable(Sender:TObject);
    procedure Explore(Sender:TObject);
  protected
    procedure Start; override;
    procedure UpdateTargets; override;
  public
    destructor Destroy; override;

  end;

implementation

uses System.SysUtils, System.IOUtils, Winapi.Messages, Vcl.ExtCtrls, BI.Arrays, BI.Persist,
     BI.Query, BI.Expression, BI.Summary, BI.Drill;

type TAccess=class(TDataItem);
function Item(Box:TComboBox):TDataItem;
begin
  Result:=TDataItem(Box.Items.Objects[Box.ItemIndex]);
end;

procedure TExplorer.Start;
var FileName:string;

  function Selector(const Title:string; X,W:Integer; Handler:TNotifyEvent):TComboBox;
  begin
    with TLabel.Create(Self) do
    begin
      Parent:=Kind.Parent;
      SetBounds(X,50,W,22);
      Caption:=Title;
    end;
    Result:=TComboBox.Create(Self);
    Result.Parent:=Kind.Parent;
    Result.Style:=csDropDownList;
    Result.SetBounds(X,73,W,26);
    Result.OnChange:=Handler;
  end;

begin
  Caption:='TeeBI | Explorador Drill';
  Example.Hide;
  Kind.Parent.Height:=112;
  Containers:=TStringList.Create(True);
  Analyzer:=TBIAnalyzer.Create;
  Sources:=Selector('Dades',16,195,LoadSource);
  Tables:=Selector('Taula',230,185,AnalyzeTable);
  Dims:=Selector('Dimensions',430,220,Explore);
  Measures:=Selector('Mesures i agregats',665,230,Explore);
  Measures.Perform(CB_SETDROPPEDWIDTH,520,0);
  Folder:=ExpandFileName(ExtractFilePath(ParamStr(0))+'..\..\sampledata\');
  for FileName in TDirectory.GetFiles(Folder,'*.bi') do
    if FileExists(ChangeFileExt(FileName,'.databi')) then
      Sources.Items.Add(ChangeFileExt(ExtractFileName(FileName),''));
  Sources.ItemIndex:=Sources.Items.IndexOf('SQLite_Demo');
  if Sources.ItemIndex<0 then Sources.ItemIndex:=0;
  LoadSource(nil);
end;

destructor TExplorer.Destroy;
begin
  Analyzer.Free;
  inherited;
  Containers.Free;
end;

procedure TExplorer.ClearView;
begin
  Pending:=-1;
  MainGrid.OnDataChange:=nil;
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

function TExplorer.LoadContainer(const Name:string):TDataItem;

  procedure Resolve(const Node:TDataItem);
  var F,Target:TDataItem;
      Parts:TArray<string>;
      I:Integer;
  begin
    for F in Node.Items.AsArray do
    begin
      if F.Kind=dkUnknown then Resolve(F);
      if not TAccess(F).IMaster.Origin.StartsWith('BISamples:|',True) then Continue;
      Parts:=TAccess(F).IMaster.Origin.Split(['|']);
      if (Length(Parts)<3) or (Sources.Items.IndexOf(Parts[1])<0) then Continue;
      Target:=LoadContainer(Parts[1]);
      for I:=2 to High(Parts) do
      begin
        Target:=Target.Items.Find(Parts[I]);
        if Target=nil then Break;
      end;
      if Target<>nil then TAccess(F).IMaster.Data:=Target;
    end;
  end;

var Index:Integer;
    FileName:string;
begin
  Index:=Containers.IndexOf(Name);
  if Index>=0 then Exit(TDataItem(Containers.Objects[Index]));
  FileName:=Folder+Sources.Items[Sources.Items.IndexOf(Name)];
  result:=TPersistence.Load(FileName+'.bi');
  // Register before following links so a return path reuses the same instance.
  Containers.AddObject(Name,result);
  TDataPersistence.Load(FileName+'.databi',result,False);
  Resolve(result);
end;

procedure TExplorer.LoadSource(Sender:TObject);
var Table:TDataItem;
begin
  ClearView;
  Tables.Clear;
  Dims.Clear;
  Measures.Clear;
  Choices:=nil;
  Containers.Clear;
  Root:=LoadContainer(Sources.Text);
  if Root.AsTable then Tables.Items.AddObject(Root.Name,Root)
  else for Table in Root.Items.AsArray do
    if Table.AsTable then Tables.Items.AddObject(Table.Name,Table);
  if Tables.Items.Count=0 then Exit;
  Tables.ItemIndex:=Tables.Items.IndexOf('Orders');
  if Tables.ItemIndex<0 then Tables.ItemIndex:=0;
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
var Q:TBIQuery;
    D,Table,Best:TDataItem;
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
  Q:=TBIQuery.Create(nil);
  try
    Q.Dimensions.Add(D);
    if D.Kind=dkDateTime then Q.Dimensions[0].DatePart:=Analyzer.Analyze(D).DatePart;
    Choices[Measures.ItemIndex].Apply(Q);
    Q.RemoveMissing.Rows:=True;
    Drill:=TBIDrill.Create(Q);
  finally
    Q.Free;
  end;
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


