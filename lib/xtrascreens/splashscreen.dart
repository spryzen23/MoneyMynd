import 'dart:async';
// import 'package:fade_out_particle/fade_out_particle.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:random_text_reveal/random_text_reveal.dart';
import 'package:moneymynd/constants.dart';
import 'package:moneymynd/wrapper.dart';
import 'package:moneymynd/xtrascreens/login.dart';
// import '../main.dart';

class Splash extends StatefulWidget {
  const Splash({Key? key}) : super(key: key);

  @override
  State<Splash> createState() => _SplashState();
}

class _SplashState extends State<Splash> {
  @override
  void initState() {
    // TODO: implement initState
    super.initState();

    Timer(Duration(seconds: 4), () {
      Navigator.pushReplacement(
          context,
          MaterialPageRoute(
              builder: (context) => Scaffold(
                  backgroundColor: AppColors.background,
                  body: StreamBuilder<User?>(
                    stream: FirebaseAuth.instance.authStateChanges(),
                    builder: (context, snapshot) {
                      if (snapshot.hasData) {
                        return Wrapper();
                      } else {
                        return Login();
                      }
                    },
                  ))));
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Row(
            children: [
              Expanded(
                  child: Image.asset(
                'assets/images/logo.png',
                height: 256,
                width: 256,
              )),
            ],
          ),
          RandomTextReveal(
            text: 'MoneyMynd',
            duration: Duration(
              milliseconds: 1500,
            ),
            style: TextStyle(fontFamily: 'Aquire', fontSize: 24, color: AppColors.black),
          ),
        ],
      ),
    );
  }
}

