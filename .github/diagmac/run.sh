#!/bin/bash
# 临时：看系统自带的五笔在大写锁定时怎样出标点
set -uo pipefail
sw_vers | paste -sd' ' -; uname -m
mkdir -p shots
for k in NSAutomaticCapitalizationEnabled NSAutomaticSpellingCorrectionEnabled NSAutomaticPeriodSubstitutionEnabled NSAutomaticQuoteSubstitutionEnabled NSAutomaticDashSubstitutionEnabled NSAutomaticTextCompletionEnabled NSAutomaticInlinePredictionEnabled; do defaults write -g $k -bool false; done
swiftc -O .github/diagmac/mactype.swift -o mactype 2>&1 | grep "error" | head -20
apple=com.apple.inputmethod.SCIM.WBX
./mactype enable $apple
perl -e 'alarm 240; exec @ARGV' ./mactype probe $apple
exit 0
