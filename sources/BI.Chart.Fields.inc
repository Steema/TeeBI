// A chart indexes all inferred fields with the same row number.
// Nested tables have their own rows, even when their counts happen to match.
function ChartRowFields(const Items:TDataArray):TDataArray;
var Field,First:TDataItem;
    N:Integer;
begin
  First:=nil;
  N:=0;
  SetLength(result,Length(Items));
  for Field in Items do
    if (Field<>nil) and not Field.AsTable and (Field.Kind<>dkUnknown) then
    begin
      if First=nil then
         First:=Field;

      if (Field.Parent=First.Parent) and (Field.Count=First.Count) then
      begin
        result[N]:=Field;
        Inc(N);
      end;
    end;
  SetLength(result,N);
end;
