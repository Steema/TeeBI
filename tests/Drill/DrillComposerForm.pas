unit DrillComposerForm;

interface

uses
  System.Classes, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, VCLBI.Visualizer, DrillSamples;

type
  TDemo = class(TForm)
    Source: TComboBox;
    Composer: TBIComposer;
    procedure FormCreate(Sender: TObject);
    procedure ChangeSource(Sender: TObject);
  private
    Samples: TDrillSamples;
  public
    destructor Destroy; override;
  end;

var
  Demo: TDemo;

implementation

uses VCLBI.Visualizer.Chart;

{$R *.dfm}

procedure TDemo.FormCreate(Sender: TObject);
begin
  Samples:=TDrillSamples.Create;
  Source.Items.Assign(Samples.Names);
  Source.ItemIndex:=Source.Items.IndexOf('AdventureWorksDW');
  if Source.ItemIndex<0 then Source.ItemIndex:=Source.Items.IndexOf('SQLite_Demo');
  ChangeSource(Source);
end;

procedure TDemo.ChangeSource(Sender: TObject);
begin
  if Source.ItemIndex<0 then Exit;
  Composer.Clear;
  Composer.Explore(Samples.Load(Source.Text));
end;

destructor TDemo.Destroy;
begin
  inherited;
  Samples.Free;
end;

end.
