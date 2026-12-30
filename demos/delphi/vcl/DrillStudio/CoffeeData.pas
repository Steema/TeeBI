unit CoffeeData;

interface

uses BI.DataItem;

function Orders:TDataItem;

implementation

uses System.SysUtils, BI.Arrays;

function Orders:TDataItem;
const
  Markets:array[0..3] of string=('Spain','France','Italy','Portugal');
  Cities:array[0..7] of string=('Barcelona','Madrid','Lyon','Paris','Rome','Milan','Porto','Lisbon');
  Products:array[0..5] of string=('Espresso','Decaf','Matcha','Earl Grey','Cocoa','Chai');
  Channels:array[0..2] of string=('Online','Retail','Wholesale');
var Day,Market,City,Product,Channel,Units,Revenue,Profit:TDataItem;
    I,D,C,P,H,N,Price:Integer;
    Seed:Cardinal;

  function Pick(Limit:Integer):Integer;
  begin
    Seed:=(Int64(Seed)*48271) mod 2147483647;
    Result:=Seed mod Cardinal(Limit);
  end;

begin
  Seed:=932;
  Result:=TDataItem.Create(True);
  Result.Name:='Orders';
  Day:=Result.Items.Add('Date',dkDateTime);
  Market:=Result.Items.Add('Market',dkText);
  City:=Result.Items.Add('City',dkText);
  Product:=Result.Items.Add('Product',dkText);
  Channel:=Result.Items.Add('Channel',dkText);
  Units:=Result.Items.Add('Units',dkInt32);
  Revenue:=Result.Items.Add('Revenue',dkInt32);
  Profit:=Result.Items.Add('Profit',dkInt32);
  Units.Additivity:=daAdditive;
  Profit.Additivity:=daAdditive;
  Revenue.Additivity:=daAdditive;
  Result.Resize(1096*8);
  for I:=0 to Result.Count-1 do
  begin
    D:=I div 8;
    Day.DateTimeData[I]:=EncodeDate(2024,1,1)+D;
    C:=Pick(8);
    P:=Pick(6);
    H:=Pick(3);
    if Pick(5)=0 then P:=C div 2;
    if (D mod 365>320) and (Pick(2)=0) then P:=4;
    Market.TextData[I]:=Markets[C div 2];
    City.TextData[I]:=Cities[C];
    Product.TextData[I]:=Products[P];
    Channel.TextData[I]:=Channels[H];
    N:=(1+Pick(9)+D div 365+Ord(C<2)*3)*(1+3*Ord(H=2));
    Price:=14+P-4*Ord(H=2);
    Units.Int32Data[I]:=N;
    Revenue.Int32Data[I]:=N*Price;
    Profit.Int32Data[I]:=N*(Price-8-P div 2)-3;
  end;
end;

end.
