// Shared by the VCL and FMX composers. The session owns the level data.
type TDrillGridAccess=class(TBIGrid);
     TDrillPanelAccess=class(TWinControl);

procedure TBIComposer.ResizeExplorer(Sender:TObject);
var H:Integer;
begin
  if FTableBox<>nil then
  begin
    (FTableBox.Parent as TControl).Width:=Round(TWinControl(Sender).Width*0.16);
    (FDimensionBox.Parent as TControl).Width:=Round(TWinControl(Sender).Width*0.20);
  end
  else (FDimensionBox.Parent as TControl).Width:=Round(TWinControl(Sender).Width*0.25);
  (FSeriesBox.Parent as TControl).Width:=Round(TWinControl(Sender).Width*0.24);
  (FAggregateBox.Parent as TControl).Width:=Round(TWinControl(Sender).Width*0.16);
  // Reserve space for the selectors and heading before splitting the plot area.
  H:=Round((TWinControl(Sender).Height-140)*0.52);
  if H<0 then H:=0;
  if FDetailPages<>nil then FDetailPages.Height:=H
  else if FDetailGrid<>nil then FDetailGrid.Height:=H;
end;

procedure DrillMargins(const Control:TControl; Left,Top,Right,Bottom:Integer);
begin
  Control.Margins.Left:=Left;
  Control.Margins.Top:=Top;
  Control.Margins.Right:=Right;
  Control.Margins.Bottom:=Bottom;
  {$IFNDEF FMX}
  Control.AlignWithMargins:=True;
  {$ENDIF}
end;

procedure TBIComposer.BuildSelectors(const Parent:TWinControl);
var Field:TDataItem;
    Name:string;

  function Selector(const Title:string; const Alignment:{$IFDEF FMX}TAlignLayout{$ELSE}TAlign{$ENDIF}):TComboBox;
  var LabelControl:TLabel;
      Panel:TWinControl;
  begin
    Panel:=NewPanel(Parent);
    // Anchor the second left-aligned panel after the table on both frameworks.
    if (Alignment=TUICommon.AlignLeft) and ((FTableBox<>nil) or (FDimensionBox<>nil)) then
      Panel.{$IFDEF FMX}Position.X{$ELSE}Left{$ENDIF}:=1000;
    if Alignment<>TUICommon.AlignRight then DrillMargins(Panel,0,0,12,0);
    Panel.Align:=Alignment;
    Panel.Parent:=Parent;
    LabelControl:=TLabel.Create(Panel);
    DrillMargins(LabelControl,0,0,0,4);
    LabelControl.Parent:=Panel;
    LabelControl.Align:=TUICommon.AlignTop;
    LabelControl.{$IFDEF FMX}Text{$ELSE}Caption{$ENDIF}:=Title;
    result:=TComboBox.Create(Panel);
    result.Parent:=Panel;
    result.Align:=TUICommon.AlignClient;
    {$IFNDEF FMX}
    result.Style:=TComboBoxStyle.csDropDownList;
    {$ENDIF}
    result.OnChange:=ChangeSelection;
  end;

begin
  FUpdating:=True;
  try
    if Length(FExploreTables)>1 then
    begin
      FTableBox:=Selector('Table',TUICommon.AlignLeft);
      for Field in FExploreTables do
      begin
        Name:=Field.Name;
        if Field.Parent<>FExploreTable.Parent then Name:=Field.FullName;
        FTableBox.Items.AddObject(Name,Field);
      end;
      FTableBox.ItemIndex:=FTableBox.Items.IndexOfObject(FExploreTable);
    end;
    FDimensionBox:=Selector('Dimension',TUICommon.AlignLeft);
    FSeriesBox:=Selector('Series',TUICommon.AlignLeft);
    FMeasureBox:=Selector('Measure',TUICommon.AlignClient);
    FAggregateBox:=Selector('Aggregate',TUICommon.AlignRight);
    LoadDimensions;
  finally
    FUpdating:=False;
  end;
end;

procedure TBIComposer.LoadDimensions;
var Field:TDataItem;
    Name:string;
begin
  FDimensionBox.Items.Clear;
  FMeasureBox.Items.Clear;
  FAggregateBox.Items.Clear;
  for Field in Analyzer.Dimensions(FExploreTable) do
  begin
    Name:=Field.Name;
    if Field.Parent<>FExploreTable then Name:=Field.Parent.Name+'.'+Name;
    FDimensionBox.Items.AddObject(Name,Field);
  end;
  FDimensionBox.ItemIndex:=FDimensionBox.Items.IndexOfObject(FExploration.Query.Dimensions[0].Data);
  LoadMeasures;
  FAggregateBox.ItemIndex:=FAggregateBox.Items.IndexOf(FExploration.Query.Measures[0].Aggregate.ToString);
  LoadSeries(True);
end;

procedure TBIComposer.LoadMeasures;
var Previous,Choice:TBIMeasureChoice;
    DimensionField:TDataItem;
    I,Selected:Integer;
    Name:string;
begin
  DimensionField:=TDataItem(FDimensionBox.Items.Objects[FDimensionBox.ItemIndex]);
  Previous:=Default(TBIMeasureChoice);
  if FMeasureBox.ItemIndex>=0 then Previous:=FChoices[FMeasureBox.ItemIndex]
  else Previous.Field:=FExploration.Query.Measures[0].Data;
  FChoices:=Analyzer.Measures(FExploreTable,DimensionField);
  FMeasureBox.Items.Clear;
  Selected:=-1;
  for I:=0 to High(FChoices) do
  begin
    Choice:=FChoices[I];
    if Choice.Field=Choice.Fact then
    begin
      Name:=Choice.Fact.Name;
      if Name='' then Name:='Rows';
    end
    else
    begin
      if Choice.Formula<>'' then Name:=Choice.Formula else Name:=Choice.Field.Name;
      if Choice.Fact<>FExploreTable then Name:=Choice.Fact.Name+'.'+Name;
    end;
    FMeasureBox.Items.Add(Name);
    if (Choice.Field=Previous.Field) and (Choice.Formula=Previous.Formula) then Selected:=I;
  end;
  if Selected<0 then
    for I:=0 to High(FChoices) do
      if FChoices[I].Field=FExploreTable then
      begin
        Selected:=I;
        Break;
      end;
  FMeasureBox.ItemIndex:=Selected;
  {$IFNDEF FMX}
  FMeasureBox.Perform(CB_SETDROPPEDWIDTH,480,0);
  {$ENDIF}
  LoadAggregates((Selected>=0) and (FChoices[Selected].Field=Previous.Field) and
                 (FChoices[Selected].Formula=Previous.Formula));
end;

procedure TBIComposer.LoadAggregates(const Preserve:Boolean);
var Choice:TBIMeasureChoice;
    Preferred:string;

  procedure Add(const Agg:TAggregate);
  begin
    if FAggregateBox.Items.IndexOf(Agg.ToString)<0 then
      FAggregateBox.Items.Add(Agg.ToString);
  end;

begin
  Preferred:='';
  if Preserve and (FAggregateBox.ItemIndex>=0) then
    Preferred:=FAggregateBox.Items[FAggregateBox.ItemIndex];
  FAggregateBox.Items.Clear;
  if FMeasureBox.ItemIndex<0 then Exit;
  Choice:=FChoices[FMeasureBox.ItemIndex];
  Add(Choice.Aggregate);
  if Choice.Field<>Choice.Fact then
  begin
    if (Choice.Formula<>'') or ((Choice.Field.Kind.IsNumeric) and
       (Analyzer.Analyze(Choice.Field).Role=frMeasure)) then
    begin
      Add(TAggregate.Sum);
      Add(TAggregate.Average);
      Add(TAggregate.Minimum);
      Add(TAggregate.Maximum);
    end;
    if Choice.Formula='' then
    begin
      Add(TAggregate.Count);
      Add(TAggregate.CountDistinct);
    end;
  end;
  FAggregateBox.ItemIndex:=FAggregateBox.Items.IndexOf(Preferred);
  if FAggregateBox.ItemIndex<0 then FAggregateBox.ItemIndex:=0;
  FAggregateBox.Enabled:=FAggregateBox.Items.Count>1;
end;

procedure TBIComposer.LoadSeries(const Initial:Boolean);
var Fact,Axis,Field,Preferred,Previous:TDataItem;
    Name:string;
    KeepNone:Boolean;
begin
  Previous:=nil;
  KeepNone:=not Initial and (FSeriesBox.ItemIndex=0);
  if Initial then Previous:=FExploration.SeriesField
  else if FSeriesBox.ItemIndex>0 then
    Previous:=TDataItem(FSeriesBox.Items.Objects[FSeriesBox.ItemIndex]);
  FSeriesBox.Items.Clear;
  FSeriesBox.Items.Add('None');
  Axis:=TDataItem(FDimensionBox.Items.Objects[FDimensionBox.ItemIndex]);
  Fact:=FChoices[FMeasureBox.ItemIndex].Fact;
  for Field in Analyzer.SeriesFields(Fact,Axis,Preferred) do
  begin
    Name:=Field.Name;
    if Field.Parent<>Fact then Name:=Field.Parent.Name+'.'+Name;
    FSeriesBox.Items.AddObject(Name,Field);
  end;
  if not Initial and (Previous=nil) and not KeepNone then Previous:=Preferred;
  FSeriesBox.ItemIndex:=FSeriesBox.Items.IndexOfObject(Previous);
  if FSeriesBox.ItemIndex<0 then FSeriesBox.ItemIndex:=0;
  FSeriesBox.Enabled:=FSeriesBox.Items.Count>1;
end;

function TBIComposer.CurrentVisual:TBIVisual;
var Axis:TDataItem;
begin
  Axis:=FExploration.Query.Dimensions[0].Data;
  result:=Analyzer.Visual(Axis,FExploration.SeriesField,FChoices[FMeasureBox.ItemIndex].Field,
    FExploration.Query.Measures[0].Aggregate,FExploration.Query.Dimensions[0].DatePart=TDateTimePart.Year);
end;

function TBIComposer.WebLayout(const Folder,UserID:string):string;
var Plan:TBIVisual;
    Path:string;
    Choice:TBIMeasureChoice;
begin
  if FExploration=nil then
    raise EArgumentException.Create('Explore a table before exporting');
  Choice:=FChoices[FMeasureBox.ItemIndex];
  if Choice.Formula<>'' then
    raise EArgumentException.Create('Calculated measures cannot be exported yet');
  Plan:=CurrentVisual;
  Path:=Folder;
  if (FTableBox<>nil) or (Choice.Fact<>FExploreTable) then Path:=Path+'|'+Choice.Fact.Name;
  if DrillLevel>0 then
    Plan:=Analyzer.Visual(Plan.Axis,nil,Plan.Measure,Plan.Aggregate,Plan.ByYear);
  if (FSummaryPlot<>nil) and (FSummaryPlot.Style in Plan.Available) then
    Plan.Style:=FSummaryPlot.Style;
  result:=TBIWebLayout.FromVisual(Path,UserID,Plan,nil,FExploration);
end;

procedure TBIComposer.LoadStyles(const Plot:TComposerPlot; const Box:TComboBox; const Source:TDataItem);
const Names:array[TComposerStyle] of string=(
  'Bar','Line','Area','Stacked bar','Stacked 100%','Stacked area','Surface','Tower',
  'Auto','Horizontal bar','Points','Pie','Donut');
var Plan:TBIVisual;
    Style,Preferred,Initial:TComposerStyle;
    Prefix:string;
    Available:TBIVisualStyles;
    Updating:Boolean;

  function CanShowPie:Boolean;
  var I:Integer;
      Value:Double;
  begin
    result:=False;
    if Source.Items.Count<>2 then Exit;
    for I:=0 to Source.Count-1 do
    begin
      Value:=Source.Items[1].NumberAt(I);
      if Value<0 then Exit(False);
      if Value>0 then result:=True;
    end;
  end;

begin
  Available:=[TComposerStyle.Bars,TComposerStyle.Lines,TComposerStyle.Areas,
              TComposerStyle.HorizontalBars,TComposerStyle.Points];
  Preferred:=TComposerStyle.Bars;
  if Plot=FSummaryPlot then
  begin
    Initial:=FInitialSummaryStyle;
    Prefix:='Summary: ';
    Plan:=CurrentVisual;
    Preferred:=Plan.Style;
    if Source.Items.Count=3 then Available:=Available+Plan.Available;
    if not Plot.SupportsGrid3D then
      Available:=Available-[TComposerStyle.Surface,TComposerStyle.Tower];
  end
  else
  begin
    Initial:=FInitialDetailStyle;
    Prefix:='Detail: ';
  end;
  if CanShowPie then
  begin
    Include(Available,TComposerStyle.Pie);
    if Plot.SupportsDonut then Include(Available,TComposerStyle.Donut);
  end;
  // Keep explicit choices, but avoid starting a dense preview with hundreds of slices.
  if Plot.PreferredStyle in Available then Preferred:=Plot.PreferredStyle
  else if (Initial in Available) and ((Source.Count<=12) or
          not (Initial in [TComposerStyle.Pie,TComposerStyle.Donut])) then Preferred:=Initial;
  if not (Preferred in Available) then Preferred:=TComposerStyle.Bars;
  if (Plot.Styles=Available) and (Plot.Style=Preferred) then Exit;

  Updating:=FUpdating;
  FUpdating:=True;
  try
    Plot.Styles:=Available;
    Plot.Style:=Preferred;
    Box.Items.Clear;
    for Style in Available do
    begin
      Box.Items.Add(Prefix+Names[Style]);
      if Style=Preferred then Box.ItemIndex:=Box.Items.Count-1;
    end;
  finally
    FUpdating:=Updating;
  end;
end;

procedure TBIComposer.ChangeStyle(Sender:TObject);
var Box:TComboBox;
    Plot:TComposerPlot;
    Style:TComposerStyle;
    I:Integer;
begin
  if FUpdating then Exit;
  Box:=TComboBox(Sender);
  if Box=FChartBox then Plot:=FSummaryPlot else Plot:=FDetailPlot;
  I:=Box.ItemIndex;
  for Style in Plot.Styles do
  begin
    if I=0 then
    begin
      Plot.PreferredStyle:=Style;
      Plot.Style:=Style;
      if Plot=FSummaryPlot then
      begin
        Plot.Display(Data,'');
        Plot.SelectRow(FHistory[DrillLevel].Row);
      end
      else if FPreview<>nil then Plot.Display(FPreview,DetailTitle);
      Exit;
    end;
    Dec(I);
  end;
end;

function TBIComposer.DetailTitle:string;
var R:Integer;
begin
  R:=FHistory[DrillLevel].Row;
  result:=Data.Items[0].DataToString(R);
  if Data.Items.Count=3 then result:=result+' / '+Data.Items[1].DataToString(R);
  result:=result+' / '+FNext.Text;
end;

procedure TBIComposer.ChangeSelection(Sender:TObject);
var Choice:TBIMeasureChoice;
    Session,Previous:TBIDrill;
begin
  if FUpdating or (FDimensionBox.ItemIndex<0) then Exit;
  Previous:=FExploration;
  FUpdating:=True;
  try
    if (FTableBox<>nil) and (Sender=FTableBox) then
    begin
      if FTableBox.ItemIndex<0 then Exit;
      Session:=Analyzer.CreateDrill(FExploreTables[FTableBox.ItemIndex],True);
      if Session=nil then
      begin
        FTableBox.ItemIndex:=FExploreTables.IndexOf(FExploreTable);
        Exit;
      end;
      FExploreTable:=FExploreTables[FTableBox.ItemIndex];
      UpdateMap;
      FExploration:=Session;
      LoadDimensions;
    end
    else
    begin
      if Sender=FDimensionBox then LoadMeasures
      else if Sender=FMeasureBox then LoadAggregates(False);
      if (FMeasureBox.ItemIndex<0) or (FAggregateBox.ItemIndex<0) then Exit;
      if (Sender=FDimensionBox) or (Sender=FMeasureBox) then LoadSeries(False);
      if FSeriesBox.ItemIndex<0 then Exit;
      Choice:=FChoices[FMeasureBox.ItemIndex];
      if not TAggregate.FromString(FAggregateBox.Items[FAggregateBox.ItemIndex],Choice.Aggregate) then Exit;
      FExploration:=Analyzer.CreateDrill(TDataItem(FDimensionBox.Items.Objects[FDimensionBox.ItemIndex]),Choice,
        TDataItem(FSeriesBox.Items.Objects[FSeriesBox.ItemIndex]));
    end;
  finally
    FUpdating:=False;
  end;
  FHistory:=nil;
  try
    ShowLevel;
  finally
    Previous.Free;
  end;
end;

procedure TBIComposer.UpdateMap;
var Plot:TComposerPlot;
begin
  FreeAndNil(FMapTab);
  if (FSummaryPlot=nil) or not FSummaryPlot.SupportsMap or
     (Analyzer.Geometry(FExploreTable)=nil) then Exit;

  // Map original features separately from the grouped drill results.
  FMapTab:=TBIPageControl(FSummaryPages).AddTab('Map');
  Plot:=PlotClass.Create(FMapTab);
  Plot.Control.Parent:=FMapTab;
  Plot.Control.Align:=TUICommon.AlignClient;
  Plot.ShowMap:=True;
  Plot.Display(FExploreTable,'');
  FSummaryPages.{$IFDEF FMX}TabIndex{$ELSE}ActivePageIndex{$ENDIF}:=TTabSheet(FMapTab).{$IFDEF FMX}Index{$ELSE}PageIndex{$ENDIF};
end;

procedure TBIComposer.BuildExplorer;
var Bar,Toolbar,Selectors:TWinControl;
    Group:TGroupGrid;

  function StyleBox:TComboBox;
  begin
    result:=TComboBox.Create(Bar);
    result.Width:=192;
    DrillMargins(result,10,0,0,0);
    result.Align:=TUICommon.AlignRight;
    {$IFNDEF FMX}
    result.Style:=TComboBoxStyle.csDropDownList;
    {$ENDIF}
    result.Parent:=Bar;
    result.OnChange:=ChangeStyle;
  end;

  procedure Tabs(Grid:TBIGrid; out Pages:TPageControl; out Plot:TComposerPlot);
  var Parent:TWinControl;
  begin
    Parent:=Grid.Parent as TWinControl;
    Pages:=TBIPageControl.Create(Group);
    Pages.Height:=Grid.Height;
    Pages.Align:=Grid.Align;
    Pages.Parent:=Parent;
    Plot:=PlotClass.Create(Group);
    Plot.OnSelect:=ChartRow;
    Plot.Control.Parent:=TBIPageControl(Pages).AddTab('Chart');
    Plot.Control.Align:=TUICommon.AlignClient;
    Grid.Parent:=TBIPageControl(Pages).AddTab('Grid');
    Grid.Align:=TUICommon.AlignClient;
    Pages.{$IFDEF FMX}TabIndex{$ELSE}ActivePageIndex{$ENDIF}:=0;
  end;

  function Button(const Title:string; const Handler:TNotifyEvent):TButton;
  begin
    result:=TButton.Create(Bar);
    result.Parent:=Bar;
    result.Width:=64;
    DrillMargins(result,0,0,10,0);
    result.{$IFDEF FMX}Text{$ELSE}Caption{$ENDIF}:=Title;
    result.Align:=TUICommon.AlignLeft;
    result.OnClick:=Handler;
  end;

begin
  Clear;
  FreeAndNil(FMain);
  Group:=TGroupGrid.CreateData(nil,nil);
  FMain:=Group;
  Group.FVisualizer:=Self;
  DoAddControl(Group,Self);
  Group.ISplitter.Visible:=False;
  FSummaryGrid:=Group.Grid;
  (FSummaryGrid.Parent as TControl).Align:=TUICommon.AlignClient;
  FSummaryGrid.OnDataChange:=SelectRow;
  TDrillGridAccess(FSummaryGrid).OnDblClick:=EnterDetail;

  Toolbar:=NewPanel(Group);
  Toolbar.Height:=94;
  DrillMargins(Group.GroupLabel,0,0,0,6);
  Toolbar.Align:=TUICommon.AlignTop;
  Toolbar.Parent:=Group.Control;
  Bar:=NewPanel(Toolbar);
  Bar.Height:=28;
  DrillMargins(Bar,0,0,0,10);
  Bar.Align:=TUICommon.AlignBottom;
  Bar.Parent:=Toolbar;
  Selectors:=NewPanel(Toolbar);
  Selectors.Align:=TUICommon.AlignClient;
  Selectors.Parent:=Toolbar;
  BuildSelectors(Selectors);
  FHome:=Button('Reset',ReturnLevel);
  FBack:=Button('Up',ReturnLevel);
  FDown:=Button('Down',EnterDetail);
  DrillMargins(FDown,10,0,0,0);
  FDown.Align:=TUICommon.AlignRight;
  FNext:=TComboBox.Create(Bar);
  FNext.Parent:=Bar;
  FNext.Align:=TUICommon.AlignClient;
  {$IFNDEF FMX}
  FNext.Style:=TComboBoxStyle.csDropDownList;
  {$ENDIF}
  FNext.OnChange:=SelectTarget;

  FDetailGrid:=TBIGrid.Create(Group);
  FDetailGrid.ReadOnly:=True;
  FDetailGrid.Align:=TUICommon.AlignBottom;
  FDetailGrid.Parent:=Group.Control;
  if PlotClass<>nil then
  begin
    Tabs(FSummaryGrid,FSummaryPages,FSummaryPlot);
    Tabs(FDetailGrid,FDetailPages,FDetailPlot);
    DrillMargins(FDetailPages,0,12,0,0);
    FSummaryPlot.PreferredStyle:=TComposerStyle.Automatic;
    FDetailPlot.PreferredStyle:=TComposerStyle.Automatic;
    FSummaryPlot.OnEnter:=EnterDetail;
    UpdateMap;
    FDetailGrid.OnDataChange:=SelectRow;
    FChartBox:=StyleBox;
    FDetailChartBox:=StyleBox;
  end;
  TDrillPanelAccess(Group.Control).OnResize:=ResizeExplorer;
  ResizeExplorer(Group.Control);
end;

procedure TBIComposer.ClearPreview;
begin
  if FDetailPlot<>nil then FDetailPlot.Display(nil,'');
  if FDetailGrid<>nil then FDetailGrid.Data:=nil;
  FreeAndNil(FPreview);
end;

procedure TBIComposer.CloseExplorer;
begin
  if FSummaryGrid=nil then Exit;
  TDrillPanelAccess(FMain.Control).OnResize:=nil;
  FSummaryGrid.OnDataChange:=nil;
  FDetailGrid.OnDataChange:=nil;
  FNext.OnChange:=nil;
  FSeriesBox.OnChange:=nil;
  FSeriesBox:=nil;
  if FChartBox<>nil then FChartBox.OnChange:=nil;
  FChartBox:=nil;
  if FDetailChartBox<>nil then FDetailChartBox.OnChange:=nil;
  FDetailChartBox:=nil;
  if FTableBox<>nil then FTableBox.OnChange:=nil;
  FTableBox:=nil;
  FExploreTables:=nil;
  FDimensionBox.OnChange:=nil;
  FMeasureBox.OnChange:=nil;
  FAggregateBox.OnChange:=nil;
  FDimensionBox:=nil;
  FMeasureBox:=nil;
  FAggregateBox:=nil;
  FChoices:=nil;
  FExploreTable:=nil;
  ClearPreview;
  FMapTab:=nil;
  FSummaryPlot:=nil;
  FDetailPlot:=nil;
  FSummaryPages:=nil;
  FDetailPages:=nil;
  FSummaryGrid:=nil;
  FDetailGrid:=nil;
  FNext:=nil;
  FreeAndNil(FMain);
  FHistory:=nil;
end;

function TBIComposer.Explore(const Table:TDataItem):Boolean;
var Preferred:TDataItem;
    Options:TDataArray;
begin
  if Table=nil then Exit(False);
  Preferred:=Table;
  if not Table.AsTable then Options:=Analyzer.Tables(Table,Preferred);
  if Preferred=nil then Exit(False);
  result:=OpenDrill(Preferred,Options,Analyzer.CreateDrill(Preferred,True),nil);
end;

function TBIComposer.Explore(const Axis,Measure,Detail,Series:TDataItem;
  const Aggregate:TAggregate):Boolean;
var Table,Preferred:TDataItem;
    Choice,Candidate:TBIMeasureChoice;
begin
  result:=False;
  if (Axis=nil) or (Measure=nil) or (Axis=Measure) then Exit;
  Table:=Measure.Parent;
  if (Table=nil) or not Table.AsTable or not Measure.Kind.IsNumeric then Exit;
  if Analyzer.Analyze(Measure).Role<>frMeasure then Exit;
  if Analyzer.Dimensions(Table).IndexOf(Axis)<0 then Exit;
  if (Series<>nil) and (Analyzer.SeriesFields(Table,Axis,Preferred).IndexOf(Series)<0) then Exit;
  if not (Aggregate in [TAggregate.Sum,TAggregate.Average,TAggregate.Minimum,
                        TAggregate.Maximum,TAggregate.Count,TAggregate.CountDistinct]) then Exit;
  for Candidate in Analyzer.Measures(Table,Axis) do
    if (Candidate.Field=Measure) and (Candidate.Formula='') then
    begin
      Choice:=Candidate;
      Choice.Aggregate:=Aggregate;
      Exit(OpenDrill(Table,nil,Analyzer.CreateDrill(Axis,Choice,Series),Detail));
    end;
end;

function TBIComposer.OpenDrill(const Table:TDataItem; const Tables:TDataArray;
  const Session:TBIDrill; const Detail:TDataItem):Boolean;
var Previous:TBIDrill;
begin
  result:=Session<>nil;
  if not result then Exit;
  Previous:=FExploration;
  CloseExplorer;
  FExploreTables:=Tables;
  FExploreTable:=Table;
  FExploration:=Session;
  try
    BuildExplorer;
    SetLength(FHistory,1);
    FHistory[0].Target:=Detail;
    ShowLevel;
  finally
    Previous.Free;
  end;
end;

function TBIComposer.DrillLevel:Integer;
begin
  if FExploration=nil then Exit(0);
  result:=FExploration.Level;
end;

procedure TBIComposer.ShowLevel;
var Field:TDataItem;
    L:Integer;
    DS:TBIDataset;
begin
  FUpdating:=True;
  try
    Data:=FExploration.Data;
    OwnsData:=False;
    L:=DrillLevel;
    SetLength(FHistory,L+1);
    FBack.Enabled:=L>0;
    FHome.Enabled:=L>0;
    TGroupGrid(FMain).GroupLabel.{$IFDEF FMX}Text{$ELSE}Caption{$ENDIF}:=
      Data.Items[0].Name+'   /   '+Data.Items[Data.Items.Count-1].Name;
    FSummaryGrid.Data:=Data;
    if FSummaryPlot<>nil then
    begin
      LoadStyles(FSummaryPlot,FChartBox,Data);
      FSummaryPlot.Display(Data,'');
    end;
    DS:=TBIDataset(FSummaryGrid.{$IFNDEF FMX}DataSource.{$ENDIF}DataSet);
    if (DS<>nil) and DS.Active and (Data.Count>0) then
      DS.RecNo:=FHistory[L].Row+1;
    FNext.Items.Clear;
    if Data.Count>0 then
      for Field in FExploration.Candidates(FHistory[L].Row) do
        if Analyzer.Analyze(Field).Role in [frDimension,frTime] then
          if Field=FExploration.Query.Dimensions[0].Data then
            FNext.Items.AddObject(FExploration.NextDatePart.ToString,Field)
          else if Field.Parent.Name='' then FNext.Items.AddObject(Field.Name,Field)
          else FNext.Items.AddObject(Field.Parent.Name+'.'+Field.Name,Field);
    FNext.ItemIndex:=FNext.Items.IndexOfObject(FHistory[L].Target);
    if (FNext.ItemIndex<0) and (FNext.Items.Count>0) then FNext.ItemIndex:=0;
    FNext.Enabled:=FNext.Items.Count>0;
  finally
    FUpdating:=False;
  end;
  SelectTarget(nil);
end;

function TBIComposer.SummaryRow:Integer;
begin
  if Length(FHistory)=0 then Exit(-1);
  result:=FHistory[DrillLevel].Row;
end;

procedure TBIComposer.SelectSummaryRow(const Row:Integer);
begin
  if (FSummaryGrid<>nil) and (Row>=0) and (Row<Data.Count) then
    ChartRow(FSummaryPlot,Row);
end;

procedure TBIComposer.ChartRow(Sender:TObject; Row:Integer);
var Grid:TBIGrid;
    DS:TBIDataset;
    Position:Integer;
begin
  if FUpdating then Exit;
  if Sender=FSummaryPlot then Grid:=FSummaryGrid else Grid:=FDetailGrid;
  DS:=TBIDataset(Grid.{$IFNDEF FMX}DataSource.{$ENDIF}DataSet);
  if (DS=nil) or not DS.Active then Exit;
  Position:=Row;
  if DS.Cursor.Index<>nil then
  begin
    Position:=0;
    while (Position<Length(DS.Cursor.Index)) and (DS.Cursor.Position(Position)<>Row) do
      Inc(Position);
    if Position=Length(DS.Cursor.Index) then Exit;
  end;
  DS.RecNo:=Position+1;
  if Sender=FSummaryPlot then SelectRow(Grid) else FDetailPlot.SelectRow(Row);
end;

procedure TBIComposer.SelectRow(Sender:TObject);
var Row:Integer;
    DS:TBIDataset;
begin
  if FUpdating or (FSummaryGrid=nil) or (csDestroying in ComponentState) then Exit;
  Row:=TBIGrid(Sender).CurrentRow;
  DS:=TBIDataset(TBIGrid(Sender).{$IFNDEF FMX}DataSource.{$ENDIF}DataSet);
  if (Row<0) or (DS=nil) or not DS.Active then Exit;
  Row:=DS.Cursor.Position(Row);
  if Sender=FDetailGrid then
  begin
    if (FPreview<>nil) and (Row>=0) and (Row<FPreview.Count) then
      FDetailPlot.SelectRow(Row);
    Exit;
  end;
  if (Row<0) or (Row>=Data.Count) or (Row=FHistory[DrillLevel].Row) then Exit;
  FHistory[DrillLevel].Row:=Row;
  SelectTarget(nil);
end;

procedure TBIComposer.SelectTarget(Sender:TObject);
var L:Integer;
begin
  if FUpdating then Exit;
  ClearPreview;
  L:=DrillLevel;
  if FSummaryPlot<>nil then FSummaryPlot.SelectRow(FHistory[L].Row);
  FHistory[L].Target:=nil;
  if FNext.ItemIndex>=0 then
  begin
    FHistory[L].Target:=TDataItem(FNext.Items.Objects[FNext.ItemIndex]);
    FPreview:=FExploration.Preview(FExploration.Query.Dimensions[0].Data,
      FHistory[L].Row,FHistory[L].Target);
    FDetailGrid.Data:=FPreview;
    if FDetailPlot<>nil then
    begin
      LoadStyles(FDetailPlot,FDetailChartBox,FPreview);
      FDetailPlot.Display(FPreview,DetailTitle);
    end;
  end;
  if FDetailPages<>nil then FDetailPages.Visible:=FPreview<>nil
  else FDetailGrid.Visible:=FPreview<>nil;
  if FDetailChartBox<>nil then FDetailChartBox.Enabled:=FPreview<>nil;
  FDown.Enabled:=FPreview<>nil;
end;

procedure TBIComposer.EnterDetail(Sender:TObject);
begin
  DrillDown;
end;

procedure TBIComposer.AnimateLevel(GoingUp,BeforeChange:Boolean; Row:Integer);
begin
  if FAnimateDrill and (FSummaryPlot<>nil) and Assigned(FSummaryPlot.OnDrill) and
     (FSummaryPages.{$IFDEF FMX}TabIndex{$ELSE}ActivePageIndex{$ENDIF}=0) then
    FSummaryPlot.OnDrill(GoingUp,BeforeChange,FSplitDrillBars,Row);
end;

function TBIComposer.DrillDown:Boolean;
var L:Integer;
begin
  result:=False;
  if FUpdating or (FPreview=nil) then Exit;
  L:=DrillLevel;
  result:=FExploration.Down(FExploration.Query.Dimensions[0].Data,
    FHistory[L].Row,FHistory[L].Target);
  if result then
  begin
    AnimateLevel(False,True,FHistory[L].Row);
    ShowLevel;
    AnimateLevel(False,False,FHistory[L].Row);
  end;
end;

procedure TBIComposer.ReturnLevel(Sender:TObject);
begin
  if Sender=FHome then DrillReset else DrillUp;
end;

procedure TBIComposer.LeaveLevel(const ToRoot:Boolean);
begin
  AnimateLevel(True,True,-1);
  // Detach consumers before Pop frees the current summary.
  FUpdating:=True;
  try
    ClearPreview;
    if FSummaryPlot<>nil then FSummaryPlot.Display(nil,'');
    FSummaryGrid.Data:=nil;
    Data:=nil;
    if ToRoot then FExploration.Reset else FExploration.Up;
  finally
    FUpdating:=False;
  end;
  ShowLevel;
  AnimateLevel(True,False,FHistory[DrillLevel].Row);
end;

function TBIComposer.DrillUp:Boolean;
begin
  result:=DrillLevel>0;
  if result then LeaveLevel(False);
end;

procedure TBIComposer.DrillReset;
begin
  if DrillLevel>0 then LeaveLevel(True);
end;
