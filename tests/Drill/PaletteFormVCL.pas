unit PaletteFormVCL;

interface

uses
  System.Classes, System.SysUtils, BI.Arrays, BI.DataItem, BI.DataSource,
  Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, VCLTee.TeEngine, VCLTee.Series,
  VCLBI.Chart.Plugin, VCLBI.Chart;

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

{$R *.dfm}

{$I PaletteDemo.inc}

end.
