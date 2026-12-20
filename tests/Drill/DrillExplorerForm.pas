unit DrillExplorerForm;

interface

uses System.Classes, Vcl.StdCtrls, DrillChartForm, BI.DataItem, BI.Analyzer;

type
  TExplorer=class(TDrillForm)
  protected
    Sources,Tables,Dims,Measures:TComboBox;
    Analyzer:TBIAnalyzer;
    Root,LocalGeo:TDataItem;
    Folder:string;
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

uses System.SysUtils, System.IOUtils, Vcl.ExtCtrls, BI.Arrays, BI.Persist,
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
  Analyzer:=TBIAnalyzer.Create;
  Sources:=Selector('Dades',16,195,LoadSource);
  Tables:=Selector('Taula',230,185,AnalyzeTable);
  Dims:=Selector('Dimensions',430,220,Explore);
  Measures:=Selector('Mesures i agregats',665,230,Explore);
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
  Root.Free;
  LocalGeo.Free;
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

procedure TExplorer.LoadSource(Sender:TObject);
var FileName:string;
    Table,F,G:TDataItem;
    Part:string;
begin
  ClearView;
  Tables.Clear;
  Dims.Clear;
  Measures.Clear;
  FreeAndNil(Root);
  FileName:=Folder+Sources.Text;
  Root:=TPersistence.Load(FileName+'.bi');
  TDataPersistence.Load(FileName+'.databi',Root,False);
  for Table in Root.Items.AsArray do
    if Table.AsTable then for F in Table.Items.AsArray do
      if TAccess(F).IMaster.Origin.StartsWith('BISamples:|GEO|') then
      begin
        // Resolve sample links locally, without configuring a persistent store.
        if LocalGeo=nil then
        begin
          LocalGeo:=TPersistence.Load(Folder+'Geo.bi');
          TDataPersistence.Load(Folder+'Geo.databi',LocalGeo,False);
        end;
        G:=LocalGeo;
        for Part in TAccess(F).IMaster.Origin.Split(['|']) do
          if not SameText(Part,'BISamples:') and not SameText(Part,'Geo') then
          begin
            G:=G.Items.Find(Part);
            if G=nil then Break;
          end;
        TAccess(F).IMaster.Data:=G;
        TAccess(F).IMaster.Origin:='';
      end;
  if Root.AsTable then Tables.Items.AddObject(Root.Name,Root)
  else for Table in Root.Items.AsArray do
    if Table.AsTable then Tables.Items.AddObject(Table.Name,Table);
  if Tables.Items.Count=0 then Exit;
  Tables.ItemIndex:=Tables.Items.IndexOf('Orders');
  if Tables.ItemIndex<0 then Tables.ItemIndex:=0;
  AnalyzeTable(nil);
end;

procedure TExplorer.AnalyzeTable(Sender:TObject);
var Table,F,D:TDataItem;
    Info:TBIFieldAnalysis;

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
  for F in Table.Items.AsArray do
  begin
    Info:=Analyzer.Analyze(F);
    if Info.HasAggregate then
      Measures.Items.AddObject(Info.Aggregate.ToString+'('+F.Name+')',F);
    if Info.Role in [frDimension,frTime] then AddDimension(F);
  end;
  for F in Table.Items.AsArray do
    if Analyzer.Analyze(F).Role=frRelation then
      for D in TBIDrill.MasterDimensions(F) do
        if Analyzer.Analyze(D).Role in [frDimension,frTime] then AddDimension(D);
  if Dims.Items.Count=0 then
    for F in Table.Items.AsArray do
      if Analyzer.Analyze(F).Role=frRelation then
        Dims.Items.AddObject(F.Name+' (clau)',F);
  Measures.Items.AddObject('Count(*)',Table);
  Measures.ItemIndex:=Measures.Items.IndexOfObject(Analyzer.BestMeasure(Table).Field);
  if Measures.ItemIndex<0 then Measures.ItemIndex:=Measures.Items.Count-1;
  if Dims.Items.Count=0 then Exit;
  Dims.ItemIndex:=Dims.Items.IndexOf('OrderDate');
  if Dims.ItemIndex<0 then Dims.ItemIndex:=0;
  Explore(nil);
end;

procedure TExplorer.Explore(Sender:TObject);
var Q:TBIQuery;
    D,M:TDataItem;
begin
  ClearView;
  if Dims.ItemIndex<0 then Exit;
  D:=Item(Dims);
  M:=Item(Measures);
  Q:=TBIQuery.Create(nil);
  try
    Q.Dimensions.Add(D);
    if D.Kind=dkDateTime then Q.Dimensions[0].DatePart:=Analyzer.Analyze(D).DatePart;
    if M=Item(Tables) then Q.Measures.Add(M,TAggregate.Count)
    else Q.Measures.Add(M,Analyzer.Analyze(M).Aggregate);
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
  SetLength(Selected,4*Dims.Items.Count+1);
  SetLength(Path,Length(Selected));
  SetLength(Route,Length(Selected)+1);
  Route[0]:=D;
  Selected[0]:=0;
  ChartTitle:=Measures.Text;
  Kind.Enabled:=True;
  Display;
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
    if I<0 then Continue;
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


