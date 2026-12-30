// Materialize one inner equijoin. The regular SQL provider handles projection,
// filtering, grouping and sorting on the resulting typed columns.
procedure MatchRows(const Dest,L,R,LKey,RKey:TDataItem);
var Heads:TDictionary<String,NativeInt>;
    Links:array of NativeInt;
    I,J,N,Capacity:NativeInt;
    K:String;

  procedure CopyRow(const Source:TDataItem; const Row,Offset:NativeInt);
  var C:Integer;
  begin
    for C:=0 to Source.Items.Count-1 do
      Dest.Items[Offset+C].CopyFrom(N,Source.Items[C],Row);
  end;

begin
  if not (((LKey.Kind in [dkInt32,dkInt64]) and (RKey.Kind in [dkInt32,dkInt64])) or
          ((LKey.Kind=dkText) and (RKey.Kind=dkText))) then
     raise ESQLParser.Create('JOIN requires two integer or two text keys');

  Heads:=TDictionary<String,NativeInt>.Create;
  try
    // Link duplicate keys in source order. NULL never matches NULL.
    SetLength(Links,R.Count);
    for J:=R.Count-1 downto 0 do
      if not RKey.Missing[J] then
      begin
        K:=RKey.DataToString(J);
        if not Heads.TryGetValue(K,Links[J]) then Links[J]:=-1;
        Heads.AddOrSetValue(K,J);
      end;

    N:=0;
    Capacity:=0;
    for I:=0 to L.Count-1 do
      if not LKey.Missing[I] and Heads.TryGetValue(LKey.DataToString(I),J) then
        while J>=0 do
        begin
          if N=Capacity then
          begin
            if Capacity>High(NativeInt) div 2 then raise ESQLParser.Create('JOIN too large');
            if Capacity=0 then Capacity:=64 else Capacity:=Capacity*2;
            Dest.Resize(Capacity);
          end;
          CopyRow(L,I,0);
          CopyRow(R,J,L.Items.Count);
          Inc(N);
          J:=Links[J];
        end;
    Dest.Resize(N);
  finally
    Heads.Free;
  end;
end;

function TSQLScript.JoinSQL(const First,FromPos:Integer):String;
var L,R,LKey,RKey,Joined:TDataItem;
    LA,RA,A,B,SourceName:String;
    Tail,Last:Integer;

  function Source(out Alias:String):TDataItem;
  begin
    Resolve(Token,Result);
    if Result=nil then Result:=Tables.Items.Find(Token);
    if Result=nil then raise ESQLParser.Create('Unknown JOIN source '+Token);
    Next;
    if SameText(Token,'LEFT') or SameText(Token,'RIGHT') or SameText(Token,'FULL') or
       SameText(Token,'CROSS') or SameText(Token,'INNER') or SameText(Token,'JOIN') then
       raise ESQLParser.Create('Expected a table alias for INNER JOIN');
    Accept('AS');
    Alias:=Identifier;
  end;

  function Key(const Table:TDataItem; const Alias,Ref:String):TDataItem;
  begin
    Result:=nil;
    if SameText(Copy(Ref,1,Length(Alias)+1),Alias+'.') then
       Result:=Table.Items.Find(Copy(Ref,Length(Alias)+2,MaxInt));
    if Result=nil then raise ESQLParser.Create('Expected JOIN key for '+Alias);
  end;

  function FieldName(const Alias,Name:String; const Other:TDataItem):String;
  begin
    if Other.Items.Find(Name)=nil then Result:=Name else Result:=Alias+'_'+Name;
  end;

  procedure Fields(const Table,Other:TDataItem; const Alias:String);
  var C:Integer;
      Col:TDataItem;
      Name:String;
  begin
    for C:=0 to Table.Items.Count-1 do
    begin
      Col:=Table.Items[C];
      Name:=FieldName(Alias,Col.Name,Other);
      if Joined.Items.Find(Name)<>nil then raise ESQLParser.Create('Duplicate JOIN column '+Name);
      Joined.Items.Add(Name,Col.Kind);
    end;
  end;

  // Rewrite only qualified identifiers, preserving literals and operators.
  function Rewrite(const Text:String):String;
  var I,J:Integer;
      S,Q:String;
      Quote:Char;
  begin
    Result:='';
    I:=1;
    while I<=Length(Text) do
    begin
      J:=I;
      if CharInSet(Text[I],['''','"','[','`']) then
      begin
        Quote:=Text[I];
        if Quote='[' then Quote:=']';
        Inc(I);
        while (I<=Length(Text)) and (Text[I]<>Quote) do Inc(I);
        Inc(I);
      end
      else if CharInSet(Text[I],['a'..'z','A'..'Z','_']) then
      begin
        while (I<=Length(Text)) and CharInSet(Text[I],['a'..'z','A'..'Z','0'..'9','_']) do Inc(I);
        if (I<=Length(Text)) and (Text[I]='.') then
        begin
          Q:=Copy(Text,J,I-J);
          Inc(I);
          while (I<=Length(Text)) and CharInSet(Text[I],['a'..'z','A'..'Z','0'..'9','_']) do Inc(I);
          S:=Copy(Text,J,I-J);
          if SameText(Q,LA) then S:=FieldName(LA,Key(L,LA,S).Name,R)
          else if SameText(Q,RA) then S:=FieldName(RA,Key(R,RA,S).Name,L)
          else raise ESQLParser.Create('Unknown JOIN alias '+Q);
          Result:=Result+S;
          Continue;
        end;
      end
      else Inc(I);
      Result:=Result+Copy(Text,J,I-J);
    end;
  end;

begin
  P:=FromPos;
  Next;
  Expect('FROM');
  L:=Source(LA);
  Accept('INNER');
  Expect('JOIN');
  R:=Source(RA);
  if SameText(LA,RA) then raise ESQLParser.Create('Duplicate JOIN alias '+LA);
  Expect('ON');
  A:=Token;
  Next;
  Expect('=');
  B:=Token;
  Next;
  if SameText(Copy(A,1,Length(LA)+1),LA+'.') then
  begin
    LKey:=Key(L,LA,A);
    RKey:=Key(R,RA,B);
  end
  else
  begin
    LKey:=Key(L,LA,B);
    RKey:=Key(R,RA,A);
  end;
  if (Token<>'') and (Token<>';') and not SameText(Token,'WHERE') and
     not SameText(Token,'GROUP') and not SameText(Token,'ORDER') and
     not SameText(Token,'LIMIT') then raise ESQLParser.Create('Unsupported JOIN clause '+Token);
  Tail:=Start;
  while (Token<>'') and (Token<>';') do
  begin
    if SameText(Token,'JOIN') then raise ESQLParser.Create('Only one JOIN is supported');
    Next;
  end;
  Last:=Start;
  SourceName:='JoinedRows';
  if Files=nil then Files:=TDataItem.Create;
  Joined:=TDataItem.Create(True);
  Files.Items.Add(Joined);
  Joined.Name:=SourceName;
  FJoined:=Joined;
  Fields(L,R,LA);
  Fields(R,L,RA);
  Result:=Rewrite(Copy(SQL,First,FromPos-First))+' FROM '+SourceName+' '+
          Rewrite(Copy(SQL,Tail,Last-Tail));
  MatchRows(Joined,L,R,LKey,RKey);
end;
