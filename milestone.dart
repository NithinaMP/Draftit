import 'dart:io';

const reset  = '\x1B[0m';
const bold   = '\x1B[1m';
const dim    = '\x1B[2m';
const green  = '\x1B[38;5;84m';
const cyan   = '\x1B[38;5;51m';
const purple = '\x1B[38;5;141m';
const yellow = '\x1B[38;5;220m';
const white  = '\x1B[38;5;255m';
const gray   = '\x1B[38;5;245m';
const dark   = '\x1B[38;5;238m';

Future<void> p(String line, {int ms = 40}) async {
  print(line);
  await Future.delayed(Duration(milliseconds: ms));
}

void main() async {
  print('\x1B[2J\x1B[H');

  // Simulate terminal context — looks like a real dev session
  await p('$gray  prosevo@dev:~/workspace\$ ${white}cat internship_summary.log$reset', ms: 60);
  await p('');
  await Future.delayed(const Duration(milliseconds: 400));

  // Top border
  await p('$dark  ╔═══════════════════════════════════════════════════════════════╗$reset');
  await p('$dark  ║$reset                                                               $dark║$reset');

  // Title
  await p('$dark  ║$reset      $purple$bold◆  INTERNSHIP SUCCESSFULLY COMPLETED$reset                      $dark║$reset');
  await p('$dark  ║$reset                                                               $dark║$reset');

  // Divider
  await p('$dark  ╠═══════════════════════════════════════════════════════════════╣$reset');
  await p('$dark  ║$reset                                                               $dark║$reset');

  // Details block
  await p('$dark  ║$reset  ${gray}Organization  $reset  ${white}${bold}Prosevo Technologies$reset                             $dark║$reset');
  await p('$dark  ║$reset  ${gray}Role          $reset  ${white}Flutter Developer Intern$reset                        $dark║$reset');
  await p('$dark  ║$reset  ${gray}Domain        $reset  ${cyan}Mobile Development · AI Integration$reset              $dark║$reset');
  await p('$dark  ║$reset  ${gray}Status        $reset  ${green}${bold}COMPLETED$reset                                         $dark║$reset');
  await p('$dark  ║$reset                                                               $dark║$reset');

  // Divider
  await p('$dark  ╠═══════════════════════════════════════════════════════════════╣$reset');
  await p('$dark  ║$reset                                                               $dark║$reset');

  // What I did
  await p('$dark  ║$reset  $white${bold}Responsibilities:$reset                                              $dark║$reset');
  await p('$dark  ║$reset                                                               $dark║$reset');
  await p('$dark  ║$reset  ${green}✓$reset  ${white}Designed and built a full-stack mobile application$reset         $dark║$reset');
  await p('$dark  ║$reset  ${green}✓$reset  ${white}Integrated AI APIs for real-time intelligent features$reset      $dark║$reset');
  await p('$dark  ║$reset  ${green}✓$reset  ${white}Implemented cloud backend with auth and live sync$reset          $dark║$reset');
  await p('$dark  ║$reset  ${green}✓$reset  ${white}Followed production-grade architecture patterns$reset            $dark║$reset');
  await p('$dark  ║$reset  ${green}✓$reset  ${white}Delivered a complete app through closed testing$reset            $dark║$reset');
  await p('$dark  ║$reset                                                               $dark║$reset');


  // Final status line
  await p('$dark  ╠═══════════════════════════════════════════════════════════════╣$reset');
  await p('$dark  ║$reset                                                               $dark║$reset');
  await p('$dark  ║$reset  ${gray}Exit Code   $reset  $green${bold}0$reset  ${gray}·$reset  ${yellow}No errors. No regrets.$reset                           $dark║$reset');
  await p('$dark  ║$reset  ${gray}Next Step   $reset  $purple${bold}Compiling the next chapter...$reset                      $dark║$reset');
  await p('$dark  ║$reset                                                               $dark║$reset');
  await p('$dark  ╚═══════════════════════════════════════════════════════════════╝$reset');

  await p('');
  await p('  ${gray}Grateful for the opportunity. Excited for what is next.$reset', ms: 60);
  await p('');
  await p('$gray  prosevo@dev:~/workspace\$$reset $dim▌$reset');
  await p('');
}