const DEPLOY_URL = "http://personality-quiz-load-balancer-208855933.us-east-1.elb.amazonaws.com";

const API_BASE =
  location.hostname === "127.0.0.1" || location.hostname === "localhost"
    ? "http://127.0.0.1:5000"
    : DEPLOY_URL;


