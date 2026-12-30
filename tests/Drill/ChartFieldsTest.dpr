program ChartFieldsTest;
{$APPTYPE CONSOLE}

uses System.SysUtils, BI.Arrays, BI.DataItem, BI.Persist;

{$I ..\..\sources\BI.Chart.Fields.inc}

procedure Check(OK:Boolean; const Msg:String);
begin
  if not OK then raise Exception.Create(Msg);
end;

var A,B,Root,Restaurants,Labels,Values,Other:TDataItem;
    Fields:TDataArray;
begin
  A:=TDataItem.Create(True);
  B:=TDataItem.Create(True);
  try
    Labels:=A.Items.Add('Label',dkText);
    Values:=A.Items.Add('Value',dkDouble);
    Other:=B.Items.Add('Other',dkDouble);
    A.Resize(2);
    B.Resize(2);
    Fields:=ChartRowFields([Labels,Other,Values]);
    Check((Length(Fields)=2) and (Fields[0]=Labels) and (Fields[1]=Values),
          'Equal row counts do not imply shared rows');
    B.Resize(3);
    Check(Length(ChartRowFields([Labels,B,Values]))=2,'Nested table');
    Check(Length(ChartRowFields([Other,Labels]))=1,'Different row counts');
  finally
    B.Free;
    A.Free;
  end;

  Root:=TPersistence.Load('sampledata\Restaurants.bi');
  try
    Restaurants:=Root.Items[0];
    Fields:=ChartRowFields(Restaurants.Items.AsArray);
    Check((Length(Fields)=4) and (Fields[0].Name='borough') and
          (Fields[1].Name='cuisine') and (Fields[2].Name='name') and
          (Fields[3].Name='restaurant_id'),'Restaurants fields');
  finally
    Root.Free;
  end;
  Writeln('Chart fields OK');
end.
