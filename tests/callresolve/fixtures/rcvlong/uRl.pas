unit uRl;
{ run_receiver_text_long.ps1 (1.61 EXT item 10): receivers longer than the old
  512-char receiver_text cap. 12 links = about 700 chars; 80 links = about 4700.
  The 'tail' chain ends on a line that holds more than the member (PROBE Long2.pas:68). }
interface
implementation
uses uRlG, uRlN;
procedure P;
var S, T: string; N: Integer; C: Char;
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
  N := S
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
    .MLen;
  C := S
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
    [1];
  N := S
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
    .Replace('@@ABCDEFGHIJKLMNOPQRSTUVWXYZ@@', 'abcdefghijkl')
    .Replace('@@ABCDEFGHIJKLMNOPQRSTUVWXYZ@@', 'abcdefghijkl')
    .Replace('@@ABCDEFGHIJKLMNOPQRSTUVWXYZ@@', 'abcdefghijkl')
    .Replace('@@ABCDEFGHIJKLMNOPQRSTUVWXYZ@@', 'abcdefghijkl')
    .Replace('@@ABCDEFGHIJKLMNOPQRSTUVWXYZ@@', 'abcdefghijkl')
    .Replace('@@ABCDEFGHIJKLMNOPQRSTUVWXYZ@@', 'abcdefghijkl')
    .Replace('@@ABCDEFGHIJKLMNOPQRSTUVWXYZ@@', 'abcdefghijkl')
    .Replace('@@ABCDEFGHIJKLMNOPQRSTUVWXYZ@@', 'abcdefghijkl')
    .MLen;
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
    .Replace('x', 'y').MCall('tail');
  N := MLen;
  T := S
    .Replace('a', 'b')
    .MCall('short');
end;
procedure Q(N: TNode);
begin
  N.Next
    .Self2.Next
    .Self2.Next
    .Self2.Next
    .Self2.Next
    .Self2.Next
    .Self2.Next
    .Self2.Next
    .Self2.Next
    .Self2.Next
    .Self2.Next
    .Self2.Next
    .Self2.Next
    .Self2.Next
    .Self2.Next
    .Self2.Next
    .Self2.Next
    .Self2.Next
    .Self2.Next
    .Self2.Next
    .Self2.Next
    .Self2.Next
    .Self2.Next
    .Self2.Next
    .Self2.Next
    .Self2.Next
    .Self2.Next
    .Self2.Next
    .Self2.Next
    .Self2.Next
    .Self2.Next
    .Self2.Next
    .Self2.Next
    .Self2.Next
    .Self2.Next
    .Self2.Next
    .Self2.Next
    .Self2.Next
    .Self2.Next
    .Self2.Next
    .Self2.Next
    .Self2.Next
    .Self2.Next
    .Self2.Next
    .Self2.Next
    .Self2.Next
    .Self2.Next
    .Self2.Next
    .Self2.Next
    .Self2.Next
    .Self2.Next
    .Self2.Next
    .Self2.Next
    .Self2.Next
    .Self2.Next
    .Self2.Next
    .Self2.Next
    .Self2.Next
    .Self2.Next
    .Self2.Next
    .Self2.Next
    .Self2.Foo;
end;

end.
