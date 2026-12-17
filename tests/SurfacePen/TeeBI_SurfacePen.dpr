program TeeBI_SurfacePen;

uses
  System.Classes, System.SysUtils, System.Math, System.Types,
  Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Graphics,
  VCLTee.Chart, VCLTee.TeCanvas, VCLTee.TeeGDIPlus, VCLTee.TeeSurfa,
  VCLTee.TeeTriSurface, VCLTee.TeeComma;

type
  TPaletteAccess=class(TCustom3DPaletteSeries);

  TSurfaceForm=class(TForm)
  private
    Chart:TChart;
    Surface:TCustom3DPaletteSeries;
    AutoHide:TCheckBox;
    Kind,Density,Stroke:TComboBox;
    Status:TPanel;
    procedure ChangeSeries(Sender:TObject);
    procedure UpdatePen(Sender:TObject);
    procedure UpdateGrid(Sender:TObject);
    procedure AfterDraw(Sender:TObject);
  public
    procedure Notification(AComponent:TComponent; Operation:TOperation); override;
    constructor Create(AOwner:TComponent); override;
  end;

procedure TSurfaceForm.Notification(AComponent:TComponent; Operation:TOperation);
begin
  if (Operation=opRemove) and (AComponent=Surface) then
     Surface:=nil;
  inherited;
end;

procedure TSurfaceForm.AfterDraw(Sender:TObject);
var R:TRect;
    Spacing:Double;
    Grid:TCustom3DGridSeries;
begin
  if (Surface=nil) or (Surface.Count=0) then
  begin
    Status.Caption:='';
    Exit;
  end;

  R:=Chart.ChartRect;
  if Surface is TCustom3DGridSeries then
  begin
    Grid:=TCustom3DGridSeries(Surface);
    Spacing:=Min(R.Width/Max(1,Grid.NumXValues),R.Height/Max(1,Grid.NumZValues));
  end
  else
    // Two triangles per square on the generated N by N grid.
    Spacing:=Sqrt(1.0*R.Width*R.Height)/Max(1,Sqrt(Surface.Count)-1);

  Status.Caption:=Format('%d x %d px    |    Separació estimada: %.2f px    |    Atenuació estimada: %.1f%%',
    [R.Width,R.Height,Spacing,TPaletteAccess(Surface).PenFade(Spacing)*100/255]);
end;

procedure TSurfaceForm.ChangeSeries(Sender:TObject);
begin
  FreeAndNil(Surface);
  case Kind.ItemIndex of
    1: Surface:=TTriSurfaceSeries.Create(Self);
    2: Surface:=TColorGridSeries.Create(Self);
  else
    Surface:=TSurfaceSeries.Create(Self);
  end;
  Chart.View3D:=not (Surface is TColorGridSeries);
  Surface.ParentChart:=Chart;
  TPaletteAccess(Surface).Pen.Color:=clBlack;
  TPaletteAccess(Surface).Pen.Visible:=True;
  Surface.UseColorRange:=True;
  Surface.StartColor:=$00A05014;
  Surface.EndColor:=$006DEAFF;
  UpdatePen(nil);
  UpdateGrid(nil);
end;

procedure TSurfaceForm.UpdatePen(Sender:TObject);
begin
  if Surface=nil then Exit;
  TPaletteAccess(Surface).Pen.Width:=Stroke.ItemIndex+1;
  if AutoHide.Checked then
     TPaletteAccess(Surface).Pen.AutoHide:=pahYes
  else
     TPaletteAccess(Surface).Pen.AutoHide:=pahNo;
  Chart.Invalidate;
end;

procedure TSurfaceForm.UpdateGrid(Sender:TObject);
var I,J,N:Integer;
    X,Z:Double;
begin
  if Surface=nil then Exit;
  N:=StrToInt(Density.Text);
  Surface.BeginUpdate;
  try
    Surface.Clear;
    if Surface is TCustom3DGridSeries then
    begin
      TCustom3DGridSeries(Surface).NumXValues:=N;
      TCustom3DGridSeries(Surface).NumZValues:=N;
    end;
    for I:=1 to N do
      for J:=1 to N do
      begin
        X:=8*(I-1)/(N-1)-4;
        Z:=8*(J-1)/(N-1)-4;
        Surface.AddXYZ(I,Sin(X)*Cos(Z)*Exp(-0.06*(X*X+Z*Z)),J);
      end;
    if Surface is TCustom3DGridSeries then
       TCustom3DGridSeries(Surface).FillGridIndex;
  finally
    Surface.EndUpdate;
  end;
end;

constructor TSurfaceForm.Create(AOwner:TComponent);
var Bar:TPanel;
    Commander:TTeeCommander;
    N:Integer;

  function Selector(X,W:Integer; const Title:string):TComboBox;
  begin
    with TLabel.Create(Self) do
    begin
      Parent:=Bar;
      SetBounds(X,14,55,20);
      Caption:=Title;
    end;
    Result:=TComboBox.Create(Self);
    Result.Parent:=Bar;
    Result.Style:=csDropDownList;
    Result.SetBounds(X+54,10,W,24);
  end;

begin
  inherited CreateNew(AOwner);
  Caption:='Surface · Pen.AutoHide';
  Position:=poScreenCenter;
  ClientWidth:=900;
  ClientHeight:=650;
  Constraints.MinWidth:=650;
  Constraints.MinHeight:=220;
  Font.Name:='Segoe UI';
  Font.Size:=10;

  Bar:=TPanel.Create(Self);
  Bar.Parent:=Self;
  Bar.Align:=alTop;
  Bar.Height:=46;
  Bar.BevelOuter:=bvNone;
  AutoHide:=TCheckBox.Create(Self);
  AutoHide.Parent:=Bar;
  AutoHide.SetBounds(14,10,120,25);
  AutoHide.Caption:='Pen.AutoHide';
  AutoHide.Checked:=True;
  Density:=Selector(148,74,'Malla');
  for N in [25,50,100,150,200] do
    Density.Items.Add(IntToStr(N));
  Density.ItemIndex:=2;
  Stroke:=Selector(298,65,'Gruix');
  for N:=1 to 3 do
    Stroke.Items.Add(IntToStr(N)+' px');
  Stroke.ItemIndex:=0;
  Kind:=Selector(442,126,'Sèrie');
  Kind.Items.Add('Surface');
  Kind.Items.Add('TriSurface');
  Kind.Items.Add('ColorGrid');
  Kind.ItemIndex:=0;

  Status:=TPanel.Create(Self);
  Status.Parent:=Self;
  Status.Align:=alBottom;
  Status.Height:=34;
  Status.BevelOuter:=bvNone;
  Chart:=TChart.Create(Self);
  Chart.Parent:=Self;
  Chart.Align:=alClient;
  Chart.Canvas:=TGDIPlusCanvas.Create;
  Chart.Color:=clWhite;
  Chart.Title.Visible:=False;
  Chart.Legend.Visible:=False;
  Chart.AxisVisible:=False;
  Chart.View3D:=True;
  Chart.View3DWalls:=False;
  Chart.View3DOptions.Orthogonal:=False;
  Chart.View3DOptions.Zoom:=75;
  Chart.View3DOptions.Rotation:=325;
  Chart.View3DOptions.Elevation:=335;
  Commander:=TTeeCommander.Create(Self);
  Commander.Parent:=Self;
  Commander.Align:=alTop;
  Commander.Panel:=Chart;
  Kind.OnChange:=ChangeSeries;
  Chart.OnAfterDraw:=AfterDraw;
  AutoHide.OnClick:=UpdatePen;
  Stroke.OnChange:=UpdatePen;
  Density.OnChange:=UpdateGrid;
  ChangeSeries(nil);
end;

var Main:TSurfaceForm;
begin
  Application.Initialize;
  Application.MainFormOnTaskbar:=True;
  Application.CreateForm(TSurfaceForm,Main);
  Application.Run;
end.
