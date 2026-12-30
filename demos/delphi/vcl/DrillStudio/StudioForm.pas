unit StudioForm;

interface

uses System.Classes, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, Vcl.ExtCtrls,
     VCLBI.Visualizer, BI.DataItem;

type
  TStudio=class(TForm)
    Header:TPanel;
    Brand:TLabel;
    Scenario:TComboBox;
    Restart:TButton;
    Courtyard:TButton;
    Guide:TLabel;
    Footer:TPanel;
    Composer:TBIComposer;
    procedure OpenCourt(Sender:TObject);
    procedure FormCreate(Sender:TObject);
    procedure Start(Sender:TObject);
  private
    Sales:TDataItem;
  public
    destructor Destroy; override;
  end;

var Studio:TStudio;

implementation

uses System.SysUtils, BI.Summary, VCLBI.Visualizer.Chart, VCLTee.TeeAnimations, CoffeeData, DrillCourt;

{$IF NOT DECLARED(TDrillAnimation)}
  {$MESSAGE FATAL 'Drill Studio requires TeeChart with TDrillAnimation'}
{$IFEND}

{$R *.dfm}

procedure TStudio.OpenCourt(Sender:TObject);
begin
  TDrillCourt.Explore(Composer);
end;

procedure TStudio.FormCreate(Sender:TObject);
begin
  Sales:=Orders;
  Start(nil);
end;

destructor TStudio.Destroy;
begin
  inherited;
  Sales.Free;
end;

procedure TStudio.Start(Sender:TObject);
const Tips:array[0..3] of string=(
  'Select a market to compare its cities below. Click Down to explore those cities, then choose Product.',
  'Select a year to compare quarters. Double-click to explore months and days.',
  'Compare profit by channel. Switch Measure to Revenue to see how the ranking changes.',
  'Which channel has the largest average order? Switch Aggregate to Sum and compare the totals in Grid.');
var Opened:Boolean;
begin
  case Scenario.ItemIndex of
    0: Opened:=Composer.Explore(Sales['Market'],Sales['Revenue'],Sales['City']);
    1: Opened:=Composer.Explore(Sales['Date'],Sales['Units']);
    2: Opened:=Composer.Explore(Sales['Product'],Sales['Profit'],Sales['Market'],Sales['Channel']);
    3: Opened:=Composer.Explore(Sales['Channel'],Sales['Revenue'],Sales['Product'],nil,TAggregate.Average);
  else Exit;
  end;
  if not Opened then raise Exception.Create('Cannot open '+Scenario.Text);
  Guide.Caption:=Tips[Scenario.ItemIndex];
end;

end.
