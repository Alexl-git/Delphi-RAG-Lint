unit uCcP;
{ DLTester DLT.CR.ChainContinuedBind: member calls whose receiver chain starts on an
  earlier line and is longer than the parser's 512-char receiver_text cap. }
interface
type
  TBox = class
    procedure MCall(const A: string);
  end;
implementation
uses uCcG;
procedure TBox.MCall(const A: string); begin end;
procedure P;
var S, T: string; B: TBox;
begin
  T := S
    .Replace('@@ABCDEFGHIJKLMNOPQRSTUVWXYZ@@', 'abcdefghijkl')
    .Replace('@@ABCDEFGHIJKLMNOPQRSTUVWXYZ@@', 'abcdefghijkl')
    .Replace('@@ABCDEFGHIJKLMNOPQRSTUVWXYZ@@', 'abcdefghijkl')
    .Replace('@@ABCDEFGHIJKLMNOPQRSTUVWXYZ@@', 'abcdefghijkl')
    .Replace('@@ABCDEFGHIJKLMNOPQRSTUVWXYZ@@', 'abcdefghijkl')
    .Replace('@@ABCDEFGHIJKLMNOPQRSTUVWXYZ@@', 'abcdefghijkl')
    .Replace('@@ABCDEFGHIJKLMNOPQRSTUVWXYZ@@', 'abcdefghijkl')
    .Replace('@@ABCDEFGHIJKLMNOPQRSTUVWXYZ@@', 'abcdefghijkl')
    .Replace('@@ABCDEFGHIJKLMNOPQRSTUVWXYZ@@', 'abcdefghijkl')
    .Replace('@@ABCDEFGHIJKLMNOPQRSTUVWXYZ@@', 'abcdefghijkl')
    .Replace('@@ABCDEFGHIJKLMNOPQRSTUVWXYZ@@', 'abcdefghijkl')
    .Replace('@@ABCDEFGHIJKLMNOPQRSTUVWXYZ@@', 'abcdefghijkl')
    .MCall('chain');
  S
    .Replace('@@ABCDEFGHIJKLMNOPQRSTUVWXYZ@@', 'abcdefghijkl')
    .Replace('@@ABCDEFGHIJKLMNOPQRSTUVWXYZ@@', 'abcdefghijkl')
    .Replace('@@ABCDEFGHIJKLMNOPQRSTUVWXYZ@@', 'abcdefghijkl')
    .Replace('@@ABCDEFGHIJKLMNOPQRSTUVWXYZ@@', 'abcdefghijkl')
    .Replace('@@ABCDEFGHIJKLMNOPQRSTUVWXYZ@@', 'abcdefghijkl')
    .Replace('@@ABCDEFGHIJKLMNOPQRSTUVWXYZ@@', 'abcdefghijkl')
    .Replace('@@ABCDEFGHIJKLMNOPQRSTUVWXYZ@@', 'abcdefghijkl')
    .Replace('@@ABCDEFGHIJKLMNOPQRSTUVWXYZ@@', 'abcdefghijkl')
    .Replace('@@ABCDEFGHIJKLMNOPQRSTUVWXYZ@@', 'abcdefghijkl')
    .Replace('@@ABCDEFGHIJKLMNOPQRSTUVWXYZ@@', 'abcdefghijkl')
    .Replace('@@ABCDEFGHIJKLMNOPQRSTUVWXYZ@@', 'abcdefghijkl')
    .Replace('@@ABCDEFGHIJKLMNOPQRSTUVWXYZ@@', 'abcdefghijkl')
    .MOne;
  T := S.Replace('@@ABCDEFGHIJKLMNOPQRSTUVWXYZ@@', 'abcdefghijkl').Replace('@@ABCDEFGHIJKLMNOPQRSTUVWXYZ@@', 'abcdefghijkl').Replace('@@ABCDEFGHIJKLMNOPQRSTUVWXYZ@@', 'abcdefghijkl').Replace('@@ABCDEFGHIJKLMNOPQRSTUVWXYZ@@', 'abcdefghijkl').Replace('@@ABCDEFGHIJKLMNOPQRSTUVWXYZ@@', 'abcdefghijkl').Replace('@@ABCDEFGHIJKLMNOPQRSTUVWXYZ@@', 'abcdefghijkl').Replace('@@ABCDEFGHIJKLMNOPQRSTUVWXYZ@@', 'abcdefghijkl').Replace('@@ABCDEFGHIJKLMNOPQRSTUVWXYZ@@', 'abcdefghijkl').Replace('@@ABCDEFGHIJKLMNOPQRSTUVWXYZ@@', 'abcdefghijkl').Replace('@@ABCDEFGHIJKLMNOPQRSTUVWXYZ@@', 'abcdefghijkl').Replace('@@ABCDEFGHIJKLMNOPQRSTUVWXYZ@@', 'abcdefghijkl').Replace('@@ABCDEFGHIJKLMNOPQRSTUVWXYZ@@', 'abcdefghijkl').
    MCall('dotabove');
  MCall('bare');
  // a line comment that ends on a period: 'x.' is no member dot.
  MCall('aftercomment');
  with B do MCall('with');
  T := S; { don't } // a brace comment with an apostrophe, then a period.
  MCall('afterbrace');
  T := S
    .Replace('a', 'b')
    .MCall('short');
end;
end.