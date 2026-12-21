unit PaletteFormFMX;

interface

uses
  System.Classes, System.SysUtils, BI.Arrays, BI.DataItem, BI.DataSource,
  FMX.Forms, FMX.Types, FMX.Controls, FMX.StdCtrls, FMX.ListBox, FMXTee.Engine, FMXTee.Series,
  FMXBI.Chart.Plugin, FMXBI.Chart;

type
  TPaletteForm = class(TForm)
    KindLabel: TLabel;
    Kind: TComboBox;
    AxisChoiceLabel: TLabel;
    AxisChoice: TComboBox;
    ModeLabel: TLabel;
    Mode: TComboBox;
    MeasuresLabel: TLabel;
    Measures: TComboBox;
    GroupingLabel: TLabel;
    Grouping: TComboBox;
    Info: TLabel;
    Plot: TBIChart;
    procedure FormCreate(Sender:TObject);
    procedure Changed(Sender:TObject);
  private
    Data,Product,Dates,Sales,Costs,Colors:TDataItem;
    procedure ShowData(K,A,M,N,G:Integer);
  public
    destructor Destroy; override;
    procedure Verify;
  end;

var PaletteForm:TPaletteForm;

implementation

{$R *.fmx}
{$DEFINE PALETTEFMX}
{$I PaletteDemo.inc}

end.
