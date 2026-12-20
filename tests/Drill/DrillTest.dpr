program DrillTest;
{$APPTYPE CONSOLE}
uses SysUtils, BI.Expression, DrillGeo, Winapi.Windows, BI.Expression.Filter, BI.Arrays, BI.DataItem, BI.Query, BI.Summary, BI.Drill, BI.DataSource;

procedure Check(OK:Boolean; const Msg:String);
begin
  if not OK then raise Exception.Create(Msg);
end;

procedure Run(Active:Boolean);
var S,C,R,T,A:TDataItem;
    Choices:TDataArray;
    Q:TBIQuery;
    D:TBIDrill;
begin
  S:=TDataItem.Create;
  Q:=TBIQuery.Create(nil);
  try
    C:=S.Items.Add('Country',dkText);
    R:=S.Items.Add('Region',dkText);
    T:=S.Items.Add('City',dkText);
    A:=S.Items.Add('Amount',dkInt32);
    S.AsTable:=True; S.Resize(4);
    C.TextData[0]:='ES'; C.TextData[1]:='ES'; C.TextData[2]:='FR'; C.TextData[3]:='ES';
    R.TextData[0]:='A'; R.TextData[1]:='B'; R.TextData[2]:='A'; R.TextData[3]:='A';
    T.TextData[0]:='X'; T.TextData[1]:='X'; T.TextData[2]:='X'; T.TextData[3]:='Y';
    A.Int32Data[0]:=10; A.Int32Data[1]:=20; A.Int32Data[2]:=40; A.Int32Data[3]:=80;
    Q.Dimensions.Add(C);
    Q.Measures.Add(A,TAggregate.Sum);
    Q.Filter.Add(T).Included.Add('X');
    Q.Filter.Enabled:=Active;
    Q.RemoveMissing.Rows:=True;
    D:=TBIDrill.Create(Q);
    try
      Check(D.Data.Count=2,'root');
      Choices:=D.Candidates(0);
      Check((Length(Choices)=2) and (Choices[0]=R) and (Choices[1]=T),'dimensions');
      Check(not D.Down(0) and (D.Level=0),'ambiguous dimension');
      Check(Length(D.Candidates(C,-1))=0,'invalid candidate row');
      Check(not D.Down(C,2,R),'invalid row');
      Check(D.Down(C,Ord(D.Data.Items[0].TextData[0]<>'ES'),R),'region');
      Check(D.Data.Count=2,'region count');
      Choices:=D.Candidates(R,0);
      Check((Length(Choices)=1) and (Choices[0]=T),'remaining city');
      Check(D.Down(Ord(D.Data.Items[0].TextData[0]<>'A')),'automatic city');
      Check(not D.CanDown(T,0) and not D.Down(0),'no more dimensions');
      Check(D.Data.Count=1+Ord(not Active),'filter');
      Check(D.Data.Items[1].DataToString(0)='10','sum');
      Check(D.Up and (D.Level=1),'up');
      Check(Length(D.Candidates(0))=1,'up candidates');
      D.Reset;
      Check(Length(D.Candidates(0))=2,'reset candidates');
      Check(D.Down(0,T) and (D.Query.Dimensions[0].Data=T),'alternate destination');
      D.Reset;
      Check((not D.CanUp) and (D.Data.Count=2),'reset');
      Check((Q.Dimensions[0].Data=C) and (Q.Filter.Enabled=Active),'original');
    finally
      D.Free;
    end;
  finally
    Q.Free;
    S.Free;
  end;
end;

procedure TestIntersection;
var S,Year,Country,City,Amount,Root:TDataItem;
    Q:TBIQuery;
    D,Other:TBIDrill;
    Row,I:Integer;
begin
  S:=TDataItem.Create;
  Q:=TBIQuery.Create(nil);
  try
    Year:=S.Items.Add('Year',dkInt32);
    Country:=S.Items.Add('Country',dkText);
    City:=S.Items.Add('City',dkText);
    Amount:=S.Items.Add('Amount',dkInt32);
    S.AsTable:=True;
    S.Resize(5);
    for I:=0 to 4 do
    begin
      Year.Int32Data[I]:=2025;
      Country.TextData[I]:='ES';
      City.TextData[I]:='X';
      Amount.Int32Data[I]:=10*(I+1);
    end;
    City.TextData[2]:='Y';
    Year.Int32Data[3]:=2024;
    Country.TextData[4]:='FR';

    Q.Dimensions.Add(Year,TDimensionStyle.Row);
    Q.Dimensions.Add(Country,TDimensionStyle.Row);
    Q.Measures.Add(Amount,TAggregate.Sum);
    Q.Measures.Add(Amount,TAggregate.Average);
    Q.SortBy.AddSort(Country,False);
    Q.RemoveMissing.Rows:=True;
    D:=TBIDrill.Create(Q);
    try
      Other:=TBIDrill.Create(Q);
      try
        Root:=D.Data;
        Row:=-1;
        for I:=0 to Root.Count-1 do
            if (Root.Items[0].Int32Data[I]=2025) and
               (Root.Items[1].TextData[I]='ES') then
               Row:=I;

        Check(D.CanDown(Country,Row),'2025 ES');
        Check(not D.Down(Row),'require source dimension');
        Check(Length(D.Candidates(Country,Row))=1,'exclude sibling and measures');
        Check(not D.Down(Country,Row,Year),'duplicate dimension');
        Check(D.Down(Country,Row,City),'country to city');
        Check((D.Query.SortBy[0].Data=City) and
              (not D.Query.SortBy[0].Ascending),'city sort');
        Check(D.Data.Count=2,'intersection count');
        I:=Ord(D.Data.Items[1].TextData[0]<>'X');
        Check(D.Data.Items[2].DataToString(I)='30','intersection sum');
        Check(D.Data.Items[3].DataToString(I)='15','intersection average');
        Check((Other.Level=0) and (Other.Data.Count=Root.Count),'independent session');
        Check(D.Up and (D.Data=Root) and (D.Query.SortBy[0].Data=Country),'restore');
        Check(not D.Up,'already at root');
        Check(D.Down(Year,Row,City),'year to city');
        Check((D.Query.Dimensions[1].Data=Country) and
              (D.Query.SortBy[0].Data=Country),'keep country');
        Check(D.Data.Count=2,'year intersection count');
        I:=Ord(D.Data.Items[0].TextData[0]<>'X');
        Check(D.Data.Items[2].DataToString(I)='30','year intersection sum');
        D.Reset;
        Check(D.Data=Root,'reset after alternate path');
      finally
        Other.Free;
      end;
    finally
      D.Free;
    end;
  finally
    Q.Free;
    S.Free;
  end;
end;

procedure TestDirect;
var Customers,Orders,Lines,CustomerID,OrderID,OwnerID,Branch,LineBranch,LineOrder:TDataItem;
    D:TBIDrill;
begin
  Customers:=TDataItem.Create(True);
  Orders:=TDataItem.Create(True);
  Lines:=TDataItem.Create(True);
  try
    CustomerID:=Customers.Items.Add('ID',dkInt32);
    Customers.Resize(3);
    CustomerID.Int32Data[0]:=1;
    CustomerID.Int32Data[1]:=2;
    CustomerID.Int32Data[2]:=3;

    OwnerID:=Orders.Items.Add('CustomerID',dkInt32);
    OrderID:=Orders.Items.Add('OrderID',dkInt32);
    Branch:=Orders.Items.Add('Branch',dkText);
    Orders.Items.Add('Cycle',dkInt32);
    Orders.Resize(3);
    OwnerID.Int32Data[0]:=2;
    OwnerID.Int32Data[1]:=1;
    OwnerID.Int32Data[2]:=1;
    OrderID.Int32Data[0]:=11;
    OrderID.Int32Data[1]:=22;
    OrderID.Int32Data[2]:=22;
    Branch.TextData[0]:='A';
    Branch.TextData[1]:='B';
    Branch.TextData[2]:='A';
    OwnerID.Master:=CustomerID;

    LineBranch:=Lines.Items.Add('Branch',dkText);
    LineOrder:=Lines.Items.Add('OrderID',dkInt32);
    Lines.Resize(4);
    LineBranch.TextData[0]:='A';
    LineBranch.TextData[1]:='A';
    LineBranch.TextData[2]:='B';
    LineBranch.TextData[3]:='B';
    LineOrder.Int32Data[0]:=11;
    LineOrder.Int32Data[1]:=22;
    LineOrder.Int32Data[2]:=22;
    LineOrder.Int32Data[3]:=22;
    LineBranch.Master:=Branch;
    LineOrder.Master:=OrderID;

    D:=TBIDrill.Create(Customers,[Customers,Orders,Lines,Orders]);
    try
      Check(Length(D.Candidates(0))=1,'unique candidate');
      Check(D.Down(0) and (D.Data.Count=2),'automatic orders');
      Check(D.Down(0) and (D.Data.Count=2),'automatic composite key');
      Check(not D.Down(0),'no further detail');
      D.Reset;
      Check(D.Down(0,Lines) and (D.Data.Count=3),'customer 1 lines');
      Check((D.Level=1) and D.Up and (D.Data=Customers),'single jump');
      Check(D.Down(1,Lines) and (D.Data.Count=1) and
            (D.Data['OrderID'].Int32Data[0]=11),'customer 2 lines');
      D.Reset;
      Check(D.Down(2,Lines) and (D.Data.Count=0),'empty jump');
      D.Reset;
      Writeln('  Salt directe a linies -> clients 1, 2 i 3: 3, 1 i 0 linies');
      Check(not D.Down(CustomerID,0,Lines),'missing relation');
      Check(D.Down(CustomerID,0,Orders),'orders');
      Check((D.Data.Count=2) and (D.Query=nil),'customer 1');
      Writeln('  Client 1 -> 2 comandes');
      Check(not D.Down(OrderID,0,Lines),'incomplete key');
      Check(D.CanDown([OrderID,Branch],0,Lines),'composite key');
      Check(D.Down([D.Data['OrderID'],D.Data['Branch']],0,Lines),'lines');
      Check((D.Data.Count=2) and (D.Data['OrderID'].Int32Data[0]=22) and
            (D.Data['Branch'].TextData[0]='B'),'filtered row');
      Writeln('  Comanda 22, oficina B -> 2 linies');
      Check(D.Up and (D.Data.Count=2),'orders restored');
      D.Reset;
      Check(D.Data=Customers,'direct reset');
      Check(D.Down(CustomerID,2,Orders) and (D.Data.Count=0),'empty detail');
      Writeln('  Client 3 -> 0 comandes');
      Check(D.Up and (D.Data=Customers),'empty up');
    finally
      D.Free;
    end;

    Orders['Cycle'].Master:=LineOrder;
    D:=TBIDrill.Create(Customers);
    try
      Check(not D.Down(0,Lines) and (D.Level=0),'cyclic route');
    finally
      D.Free;
    end;
    Orders['Cycle'].Master:=nil;
    Lines.Items.Add('Customer',dkInt32).Master:=CustomerID;
    D:=TBIDrill.Create(Customers,[Orders,Lines]);
    try
      Check(Length(D.Candidates(0))=2,'two candidates');
      Check(not D.Down(0) and (D.Level=0),'require explicit destination');
      Check(D.Down(0,Orders),'explicit destination');
      Writeln('  Dues destinacions -> tria explicita. Cicle rebutjat.');
    finally
      D.Free;
    end;
    Orders.Items.Add('OtherCustomer',dkInt32).Master:=CustomerID;
    D:=TBIDrill.Create(Customers);
    try
      Check(not D.Down(CustomerID,0,Orders),'ambiguous relation');
    finally
      D.Free;
    end;
  finally
    Lines.Free;
    Orders.Free;
    Customers.Free;
  end;
end;

procedure TestDates;
var S,F,A,P:TDataItem;
    Q:TBIQuery;
    D:TBIDrill;
    I:Integer;
begin
  S:=TDataItem.Create(True);
  Q:=TBIQuery.Create(nil);
  try
    F:=S.Items.Add('Date',dkDateTime);
    A:=S.Items.Add('Sales',dkInt32);
    S.Resize(6);
    F.DateTimeData[0]:=EncodeDate(2024,2,29)+EncodeTime(23,59,59,999);
    F.DateTimeData[1]:=EncodeDate(2024,2,1);
    F.DateTimeData[2]:=EncodeDate(2024,3,1);
    F.DateTimeData[3]:=EncodeDate(2024,4,1);
    F.DateTimeData[4]:=EncodeDate(2025,2,1);
    F.DateTimeData[5]:=EncodeDate(2025,1,1);
    for I:=0 to 5 do A.Int32Data[I]:=1 shl I;
    Q.Dimensions.Add(F).DatePart:=TDateTimePart.Year;
    Q.Measures.Add(A,TAggregate.Sum);
    Q.RemoveMissing.Rows:=True;
    D:=TBIDrill.Create(Q);
    try
      Check(D.Down(0),'year');
      Check((D.Data.Count=2) and (D.Data.Items[1].NumberAt(0)=7),'quarter');
      P:=D.Preview(F,0,F);
      try
        Check((P.Count=2) and (D.Level=1),'month preview');
      finally
        P.Free;
      end;
      Check(D.Down(0) and (D.Data.Items[1].NumberAt(0)=3),'february');
      Check(D.Down(0) and (D.Data.Count=2) and (D.Data.Items[0].Int32Data[1]=29),'leap day');
      Check(not D.Down(0),'last day');
      D.Reset;
      Check(D.Down(1) and D.Down(0) and D.Down(1) and
            (D.Data.Items[1].NumberAt(0)=16),'february next year');
      Writeln('OK  Any, trimestre, mes i dia');
    finally
      D.Free;
    end;
  finally
    Q.Free;
    S.Free;
  end;
end;

procedure TestGeo;
var Sales,Counties,Towns:TDataItem;
    Groups:TArray<TCursorIndex>;
    Bin:TNativeInteger;
    Row:Integer;
    I,J,N:Integer;
    Total,Expected,Subtotal:Int64;
    Choices:TDataArray;
    Q:TBIQuery;
    D:TBIDrill;
begin
  Sales:=GeoSales(Counties,Towns);
  Q:=TBIQuery.Create(nil);
  try
    Choices:=TBIDrill.MasterDimensions(Sales['Municipi']);
    Check(Choices.Exists(Towns['Name']) and Choices.Exists(Counties['Name']) and
          (Length(Choices)=2),'Geo master choices');
    Groups:=TBIDrill.MasterGroups(Sales['Municipi'],Counties['Name'],nil);
    Check(Length(Groups)=Counties.Count,'Geo master groups');
    N:=0;
    for I:=0 to High(Groups) do
      for Row in Groups[I] do
      begin
        Check(Towns['Comarca'].TextData[Row div 9]=
              Counties['ID'].TextData[Counties['Name'].TextData.IndexOf(
              TTextMap(Counties['Name'].DataMap)[I])],'Geo source row');
        Inc(N);
      end;
    Check(N=Sales.Count,'Geo source count');
    Groups:=TBIDrill.MasterGroups(Sales['Municipi'],Towns['Name'],[Sales.Count-1,Sales.Count-2,0]);
    Check(Towns['Name'].FindInMap(Towns.Count-1,Bin) and (Length(Groups[Bin])=2) and
          (Groups[Bin][0]=Sales.Count-1) and (Groups[Bin][1]=Sales.Count-2),'Geo filtered order');
    Q.Dimensions.Add(Counties['Name']);
    Q.Measures.Add(Sales['Vendes'],TAggregate.Sum);
    Q.RemoveMissing.Rows:=True;
    D:=TBIDrill.Create(Q);
    try
      Writeln('Geo: ',D.Data.Count,' comarques, ',Towns.Count,' municipis');
      Check(D.Data.Count=Counties.Count,'counties');
      Choices:=D.Candidates(0);
      Check(Choices.Exists(Towns['Name']),'discover towns');
      Check(not Choices.Exists(Towns['Vegueria'].Master.Parent['Name']),'ambiguous vegueria');
      Check(not Choices.Exists(Towns['ID']),'exclude joins');
      Expected:=0;
      for I:=0 to Sales.Count-1 do Inc(Expected,Sales['Vendes'].Int32Data[I]);
      N:=0;
      Total:=0;
      for I:=0 to Counties.Count-1 do
      begin
        Subtotal:=Round(D.Data.Items[1].NumberAt(I));
        Check(D.Down(I,Towns['Name']),'towns');
        Inc(N,D.Data.Count);
        for J:=0 to D.Data.Count-1 do
        begin
          Dec(Subtotal,Round(D.Data.Items[1].NumberAt(J)));
          Inc(Total,Round(D.Data.Items[1].NumberAt(J)));
        end;
        Check(Subtotal=0,'county total');
        Check(D.Up,'county up');
      end;
      Check((N=Towns.Count) and (Total=Expected),'geo total');
      Check(D.Down(0,Towns['Name']) and D.Down(0,Sales['Producte']),'back to facts');
      Check(D.Data.Count=3,'products');
      Writeln('OK  Geo: ',Total,' en vendes, ',Sales.Count,' registres');
    finally
      D.Free;
    end;
  finally
    Q.Free;
    Sales.Free;
  end;
end;

procedure RunTests(const Choice:String);
begin
  if (Choice='1') or (Choice='3') then
  begin
    Run(True);
    Run(False);
    Writeln('OK  Pais -> regio -> ciutat, amb filtre i sense');
    TestDates;
    TestGeo;
    TestIntersection;
    Writeln('OK  Any i pais, suma, mitjana, ordre i sessions independents');
  end;
  if (Choice='2') or (Choice='3') then
  begin
    TestDirect;
    Writeln('OK  Mestre-detall, claus compostes i historial');
  end;
end;

var Choice:String;
    Mode:DWORD;
    Interactive:Boolean;
begin
  Interactive:=GetConsoleMode(GetStdHandle(STD_INPUT_HANDLE),Mode) and
               not SameText(ParamStr(1),'--batch');
  Choice:='3';
  repeat
    try
      RunTests(Choice);
    except
      on E:Exception do
      begin
        Writeln('ERROR  ',E.Message);
        ExitCode:=1;
      end;
    end;
    if not Interactive then
       Break;
    Writeln;
    Write('1 Consultes   2 Mestre-detall   3 Tot   Enter per sortir > ');
    Readln(Choice);
  until Choice='';
end.
